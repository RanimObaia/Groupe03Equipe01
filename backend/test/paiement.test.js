// Tests du paiement dhmad : node --test (aucune connexion à Firebase ni à dhmad)
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('path');

// 1. On remplace src/config/firebase.js par la fausse base AVANT de charger l'API
const fake = require('./fake-firebase');
require.cache[require.resolve('../src/config/firebase')] = {
  id: path.resolve(__dirname, '../src/config/firebase.js'), filename: path.resolve(__dirname, '../src/config/firebase.js'),
  loaded: true, exports: fake,
};
Object.assign(process.env, {
  dhmad_API_URL: 'https://dhmad.test/api/v1', dhmad_API_KEY: 'cle-test', dhmad_WALLET_ID: 'wallet-test',
  WEB_APP_URL: 'http://web.test', BACKEND_PUBLIC_URL: 'http://api.test', MAIL_USER: 'x', MAIL_APP_PASSWORD: 'y',
});

// 2. Faux dhmad : on garde les demandes reçues et on choisit le statut des paiements
const dhmadRecu = [];
const paiementsDhmad = new Map();
const vraiFetch = global.fetch;
global.fetch = async (url, options = {}) => {
  if (!String(url).startsWith('https://dhmad.test')) return vraiFetch(url, options);
  dhmadRecu.push({ url: String(url), options });
  if (url.endsWith('/charges') && options.method === 'POST') {
    const ref = `ref${dhmadRecu.length}`;
    paiementsDhmad.set(ref, { status: 'pending', amount: Math.round(JSON.parse(options.body).amount * 1000) });
    return new Response(JSON.stringify({ charge: { id: ref, url: `https://pay.test/${ref}` } }), { status: 200 });
  }
  const ref = decodeURIComponent(url.split('/charges/')[1]);
  const p = paiementsDhmad.get(ref);
  return new Response(JSON.stringify({ charge: { status: p.status === 'completed' ? 'paid' : p.status, amountTnd: p.amount / 1000 } }), { status: 200 });
};

// 3. Faux envoi d'email
const emails = [];
require('../src/services/email').remplacerTransportPourTests({ sendMail: async (m) => emails.push(m) });

const app = require('../src/app');
let base;
const serveur = app.listen(0);
test.before(() => { base = `http://127.0.0.1:${serveur.address().port}/api`; });
test.after(() => serveur.close());

const ETU = 'etu1|student|etu1@test.tn';
const AUTRE = 'etu2|student|etu2@test.tn';
async function appeler(methode, chemin, jeton, corps) {
  const r = await vraiFetch(`${base}${chemin}`, {
    method: methode,
    headers: { 'Content-Type': 'application/json', ...(jeton ? { Authorization: `Bearer ${jeton}` } : {}) },
    body: corps ? JSON.stringify(corps) : undefined,
  });
  return { status: r.status, body: await r.json() };
}
async function nouvelleCommande(id, montant = 9000) {
  await fake.db.collection('users').doc('etu1').set({ nom: 'Oueslati', prenom: 'Eya' });
  await fake.db.collection('orders').doc(id).set({
    code: `CS-${id.toUpperCase()}`, idEtudiant: 'etu1', emailEtudiant: 'etu1@test.tn', idCommerce: 's1',
    commerce: { nom: 'Boulangerie Le Fournil', adresse: 'Rue de la Liberté, Tunis' },
    lignes: [{ offreId: 'o1', titre: 'Lot de viennoiseries', quantite: 2, prixUnitaire: montant / 2, prixInitial: 12000 }],
    montantTotal: montant, statut: 'EN_ATTENTE_PAIEMENT', paiement: null, qrCode: null,
    heureDebutRecuperation: fake.Timestamp.fromMillis(Date.now() + 3600e3),
    heureFinRecuperation: fake.Timestamp.fromMillis(Date.now() + 7200e3),
  });
}
const commande = async (id) => fake.cloner(fake.store.get(`orders/${id}`));

test('init : crée le lien dhmad avec le bon montant et les bonnes URL', async () => {
  await nouvelleCommande('c1');
  const r = await appeler('POST', '/payments/init', ETU, { commandeId: 'c1' });
  assert.equal(r.status, 200);
  assert.match(r.body.payUrl, /^https:\/\/pay\.test\//);
   const envoye = JSON.parse(dhmadRecu.at(-1).options.body);
  assert.equal(dhmadRecu.at(-1).options.headers.Authorization, 'Bearer cle-test');
  assert.equal(envoye.amount, 9); // dinars : 9000 millimes
  assert.equal(envoye.currency, 'TND');
  assert.equal(envoye.merchantReference, 'campussave_c1');
  assert.equal(envoye.redirectUrl, 'http://web.test/paiement/retour?commande=c1');
  assert.equal(envoye.metadata.commandeId, 'c1');
  const c = await commande('c1');
  assert.equal(c.paiement.statut, 'INITIE');
  assert.equal(c.statut, 'EN_ATTENTE_PAIEMENT');
});

test('init deux fois (double clic) : le même lien, un seul appel à dhmad', async () => {
  const avant = dhmadRecu.length;
  const r = await appeler('POST', '/payments/init', ETU, { commandeId: 'c1' });
  assert.equal(r.status, 200);
  assert.equal(dhmadRecu.length, avant);
});

test("init : refusé pour la commande d'un autre étudiant, sans jeton, ou sans commandeId", async () => {
  assert.equal((await appeler('POST', '/payments/init', AUTRE, { commandeId: 'c1' })).status, 404);
  assert.equal((await appeler('POST', '/payments/init', null, { commandeId: 'c1' })).status, 401);
  assert.equal((await appeler('POST', '/payments/init', 'm1|merchant|m@t.tn', { commandeId: 'c1' })).status, 403);
  assert.equal((await appeler('POST', '/payments/init', ETU, {})).body.code, 'VALIDATION');
});

test('webhook pendant que le paiement est en cours : rien ne change', async () => {
  const ref = (await commande('c1')).paiement.reference;
  const r = await appeler('GET', `/payments/webhook?payment_ref=${ref}`);
  assert.equal(r.body.statut, 'EN_ATTENTE_PAIEMENT');
  assert.equal(emails.length, 0);
});

test('webhook après paiement réussi : Payée, QR code, un seul email même si appelé deux fois', async () => {
  const ref = (await commande('c1')).paiement.reference;
  paiementsDhmad.set(ref, { status: 'completed', amount: 9000, transactions: [{ status: 'validée', method: 'bank_card' }] });
  const r = await appeler('GET', `/payments/webhook?payment_ref=${ref}`);
  assert.equal(r.status, 200);
  assert.equal(r.body.statut, 'PAYEE');
  const c = await commande('c1');
  assert.equal(c.paiement.statut, 'REUSSI');
  assert.equal(c.paiement.methode, 'dhmad');
  assert.equal(c.qrCode.code, 'CS-C1');
  assert.equal(c.qrCode.estUtilise, false);
  assert.equal(c.emailEnvoye, true);
  assert.equal(emails.length, 1);
  assert.equal(emails[0].to, 'etu1@test.tn');
  assert.match(emails[0].subject, /CS-C1/);
  assert.match(emails[0].html, /9,000 DT/);
  assert.match(emails[0].html, /Boulangerie Le Fournil/);
  assert.match(emails[0].html, new RegExp(ref));
  assert.equal(emails[0].attachments[0].cid, 'qrcode');
  assert.ok(emails[0].attachments[0].content.length > 100); // image PNG du QR code

  await appeler('GET', `/payments/webhook?payment_ref=${ref}`); // dhmad rappelle
  assert.equal(emails.length, 1);
});

test('init sur une commande déjà payée : refusé', async () => {
  const r = await appeler('POST', '/payments/init', ETU, { commandeId: 'c1' });
  assert.equal(r.status, 409);
  assert.equal(r.body.code, 'COMMANDE_DEJA_PAYEE');
});

test('montant dhmad différent de la commande : pas validée', async () => {
  await nouvelleCommande('c2', 5000);
  await appeler('POST', '/payments/init', ETU, { commandeId: 'c2' });
  const ref = (await commande('c2')).paiement.reference;
  paiementsDhmad.set(ref, { status: 'completed', amount: 100, transactions: [{ status: 'échouée' }] });
  const r = await appeler('GET', `/payments/webhook?payment_ref=${ref}`);
  assert.equal(r.body.statut, 'EN_ATTENTE_PAIEMENT');
});


test('webhook : référence manquante ou inconnue', async () => {
  assert.equal((await appeler('GET', '/payments/webhook')).status, 400);
  assert.equal((await appeler('GET', '/payments/webhook?payment_ref=inconnue')).status, 404);
});

test('dhmad non configuré : erreur claire 503', async () => {
  await nouvelleCommande('c4');
  const cle = process.env.dhmad_API_KEY;
  delete process.env.dhmad_API_KEY;
  const r = await appeler('POST', '/payments/init', ETU, { commandeId: 'c4' });
  process.env.dhmad_API_KEY = cle;
  assert.equal(r.status, 503);
  assert.equal(r.body.code, 'PAIEMENT_INDISPONIBLE');
});

