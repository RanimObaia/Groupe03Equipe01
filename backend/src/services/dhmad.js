// Passerelle DHMAD (sandbox) — API "Charges" : https://docs.dhmad.tn/api-reference/charges/create-charge.md
// Même interface que konnect.js pour le reste du code :
//   initierPaiement → { payUrl, paymentRef }
//   lirePaiement    → { status, amount (millimes), transactions }
// Montants : le projet travaille en millimes, DHMAD en dinars (120 = 120 TND).
const { httpError } = require("../utils/http");

const nom = "dhmad";

async function appel(chemin, options = {}) {
  const base = process.env.DHMAD_API_URL; // sandbox : https://sandbox.dhmad.tn/api/v1
  const cle = process.env.DHMAD_API_KEY; // sk_sandbox_...
  if (!base || !cle) {
    throw httpError(
      503,
      "PAIEMENT_INDISPONIBLE",
      "Le paiement en ligne n'est pas configuré sur le serveur."
    );
  }
  let reponse;
  try {
    reponse = await fetch(`${base}${chemin}`, {
      ...options,
      headers: {
        Authorization: `Bearer ${cle}`,
        "Content-Type": "application/json",
      },
    });
  } catch (err) {
    console.error("DHMAD injoignable :", err.message);
    throw httpError(
      502,
      "DHMAD_INJOIGNABLE",
      "Le service de paiement est injoignable. Réessaie dans un instant."
    );
  }
  const data = await reponse.json().catch(() => ({}));
  if (!reponse.ok) {
    console.error(
      "DHMAD a refusé la demande :",
      reponse.status,
      JSON.stringify(data)
    );
    throw httpError(
      502,
      "DHMAD_ERREUR",
      "Le service de paiement a refusé la demande."
    );
  }
  return data;
}

// Crée une "charge" DHMAD (lien de paiement hébergé)
async function initierPaiement({
  montant,
  description,
  commandeId,
  email,
  successUrl,
}) {
  const data = await appel("/charges", {
    method: "POST",
    body: JSON.stringify({
      title: String(description || "Commande CampusSave").slice(0, 200),
      amount: montant / 1000, // millimes → dinars
      currency: "TND",
      merchantReference: `campussave_${commandeId}`, // unique par commande (lettres, chiffres, _ - : .)
      redirectUrl: successUrl, // doit être autorisée dans le Developer Dashboard DHMAD
      receiptEmail: email || undefined,
      metadata: { commandeId: String(commandeId) },
    }),
  });
  const charge = data.charge || {};
  if (!charge.url || !charge.id) {
    console.error("Réponse DHMAD inattendue :", JSON.stringify(data));
    throw httpError(
      502,
      "DHMAD_ERREUR",
      "Réponse inattendue du service de paiement."
    );
  }
  return { payUrl: charge.url, paymentRef: String(charge.id) };
}

// Lit l'état réel de la charge chez DHMAD et le met au format attendu par services/paiement.js
async function lirePaiement(paymentRef) {
  const data = await appel(`/charges/${encodeURIComponent(paymentRef)}`);
  const charge = data.charge || {};
  const statut = String(charge.status || "").toLowerCase();
  const dinars = Number(charge.amountTnd ?? charge.amount);
  return {
    status: statut === "paid" ? "completed" : statut,
    amount: Math.round(dinars * 1000), // dinars → millimes (comparé à commande.montantTotal)
    transactions: [],
  };
}

function estReussi(paiement) {
  return Boolean(paiement) && paiement.status === "completed";
}

const STATUTS_ECHEC = [
  "failed",
  "expired",
  "canceled",
  "cancelled",
  "rejected",
];
function estEchoue(paiement) {
  return (
    Boolean(paiement) &&
    STATUTS_ECHEC.includes(String(paiement.status).toLowerCase())
  );
}

module.exports = { nom, initierPaiement, lirePaiement, estReussi, estEchoue };
