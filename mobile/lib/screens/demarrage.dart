import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../services/session.dart';
import '../theme.dart';
import '../widgets/communs.dart';

// Présentation au premier lancement (3 écrans), puis connexion
class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.onFini});
  final VoidCallback onFini;
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _pages = PageController();
  int _i = 0;
  static const _contenu = [
    (Icons.search, 'Découvre', 'Les restaurants, cafés et boulangeries autour de l\'ESSECT vendent leurs invendus du jour à moitié prix ou moins.'),
    (Icons.credit_card, 'Réserve et paie', 'Paie en ligne par carte. Tu reçois un e-mail de confirmation avec ton QR code.'),
    (Icons.qr_code_2, 'Récupère', 'Passe au commerce pendant le créneau et montre ton QR code. Chaque repas sauvé évite 2,5 kg de CO2.'),
  ];

  Future<void> _fin() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('campussave.onboarding', true);
    widget.onFini();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.pin,
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _fin, child: const Text('Passer', style: TextStyle(color: C.creme)))),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _contenu.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (_, i) {
                final (icone, titrePage, texte) = _contenu[i];
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 120, height: 136,
                      decoration: const BoxDecoration(color: C.vert, borderRadius: BorderRadius.only(topLeft: Radius.circular(60), topRight: Radius.circular(60), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(18))),
                      child: Icon(icone, color: C.creme, size: 54),
                    ),
                    const SizedBox(height: 40),
                    Text(titrePage, style: const TextStyle(fontFamily: titre, fontSize: 44, color: Colors.white, fontWeight: FontWeight.w500, height: 1)),
                    const SizedBox(height: 16),
                    Text(texte, style: const TextStyle(color: Color(0xFFB9CFC2), fontSize: 17, height: 1.4)),
                  ]),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
            child: Row(children: [
              ...List.generate(_contenu.length, (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 6),
                    width: i == _i ? 24 : 8, height: 8,
                    decoration: BoxDecoration(color: i == _i ? C.creme : C.pinClair, borderRadius: BorderRadius.circular(99)),
                  )),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.creme, foregroundColor: C.pin),
                onPressed: () => _i < _contenu.length - 1 ? _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut) : _fin(),
                child: Text(_i < _contenu.length - 1 ? 'Suivant' : 'Commencer'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class Connexion extends StatefulWidget {
  const Connexion({super.key});
  @override
  State<Connexion> createState() => _ConnexionState();
}

class _ConnexionState extends State<Connexion> {
  final _email = TextEditingController(text: kUseMock ? 'etudiant@demo.campussave.tn' : '');
  final _mdp = TextEditingController(text: kUseMock ? 'demo' : '');
  String _erreur = '';
  bool _envoi = false;

  Future<void> _valider() async {
    setState(() { _envoi = true; _erreur = ''; });
    try {
      await context.read<Session>().connexion(_email.text, _mdp.text);
    } catch (e) {
      setState(() => _erreur = '$e');
    }
    if (mounted) setState(() => _envoi = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 24),
          Row(children: [
            const CircleAvatar(radius: 18, backgroundColor: C.vert, child: Icon(Icons.room_service, color: C.creme, size: 20)),
            const SizedBox(width: 10),
            Text('CampusSave', style: styleTitre(context, taille: 22)),
          ]),
          const SizedBox(height: 40),
          Text('Content de te revoir', style: styleTitre(context, taille: 34)),
          const SizedBox(height: 8),
          Text('Connecte-toi pour sauver ton prochain repas.', style: TextStyle(color: Theme.of(context).hintColor)),
          if (kUseMock) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.blePale, borderRadius: BorderRadius.circular(12)),
              child: const Text('Mode démo : n\'importe quelle adresse et n\'importe quel mot de passe.', style: TextStyle(color: C.ble)),
            ),
          ],
          const SizedBox(height: 24),
          if (_erreur.isNotEmpty) ...[MessageErreur(_erreur), const SizedBox(height: 16)],
          TextField(controller: _email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'Adresse e-mail')),
          const SizedBox(height: 14),
          TextField(controller: _mdp, obscureText: true, autofillHints: const [AutofillHints.password], decoration: const InputDecoration(labelText: 'Mot de passe'), onSubmitted: (_) => _valider()),
          const SizedBox(height: 22),
          FilledButton(onPressed: _envoi ? null : _valider, child: Text(_envoi ? 'Connexion…' : 'Se connecter')),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Inscription())), child: const Text('Créer un compte')),
        ]),
      ),
    );
  }
}

class Inscription extends StatefulWidget {
  const Inscription({super.key});
  @override
  State<Inscription> createState() => _InscriptionState();
}

class _InscriptionState extends State<Inscription> {
  final _cle = GlobalKey<FormState>();
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _tel = TextEditingController();
  final _mdp = TextEditingController();
  final _confirmation = TextEditingController();
  final _etab = TextEditingController(text: 'ESSECT');
  String _role = 'student'; // 'student' ou 'merchant' (mêmes valeurs que le Web)
  bool _cgu = false;
  String _erreur = '';
  bool _envoi = false;

  // Mêmes règles que web/src/utils/motDePasse.js
  static final _regles = <(String, bool Function(String))>[
    ('8 caractères minimum', (m) => m.length >= 8),
    ('Une lettre minuscule (a-z)', (m) => RegExp(r'[a-z]').hasMatch(m)),
    ('Une lettre majuscule (A-Z)', (m) => RegExp(r'[A-Z]').hasMatch(m)),
    ('Un chiffre (0-9)', (m) => RegExp(r'\d').hasMatch(m)),
    ('Un caractère spécial (! @ # \$ % …)', (m) => RegExp(r'[^A-Za-z0-9\s]').hasMatch(m)),
  ];

  @override
  void dispose() {
    for (final c in [_prenom, _nom, _email, _tel, _mdp, _confirmation, _etab]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _valider() async {
    if (!_cle.currentState!.validate()) return;
    if (!_cgu) { setState(() => _erreur = 'Accepte les conditions d\'utilisation pour continuer.'); return; }
    setState(() { _envoi = true; _erreur = ''; });
    try {
      await context.read<Session>().inscription(
        prenom: _prenom.text.trim(), nom: _nom.text.trim(), email: _email.text.trim(), telephone: _tel.text.trim(),
        mdp: _mdp.text, role: _role, etablissement: _role == 'student' ? _etab.text.trim() : null,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() { _erreur = '$e'; _envoi = false; });
    }
  }

  String? _requis(String? v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null;

  String? _verifierMdp(String? v) {
    final m = v ?? '';
    return _regles.every((r) => r.$2(m))
        ? null
        : 'Mot de passe trop faible : 8 caractères minimum avec une minuscule, une majuscule, un chiffre et un caractère spécial.';
  }

  Widget _forceMdp() {
    final m = _mdp.text;
    final n = _regles.where((r) => r.$2(m)).length;
    final libelle = m.isEmpty ? '—' : (n <= 2 ? 'Faible' : n <= 4 ? 'Moyen' : 'Fort');
    final couleur = n <= 2 ? Colors.red : n <= 4 ? Colors.orange : Colors.green;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: List.generate(5, (i) => Expanded(child: Container(
            height: 5, margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
            decoration: BoxDecoration(color: i < n ? couleur : Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(99)),
          )))),
      const SizedBox(height: 6),
      Text('Force : $libelle', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13, fontWeight: FontWeight.w600)),
      for (final r in _regles)
        Text('${r.$2(m) ? '✓' : '○'} ${r.$1}', style: TextStyle(fontSize: 13, color: r.$2(m) ? Colors.green : Theme.of(context).hintColor)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Créer un compte')),
      body: Form(
        key: _cle,
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Text('Rejoins CampusSave et sauve des repas à petit prix.', style: TextStyle(color: Theme.of(context).hintColor)),
          const SizedBox(height: 16),
          if (_erreur.isNotEmpty) ...[MessageErreur(_erreur), const SizedBox(height: 16)],
          const Text('Je suis', style: TextStyle(fontWeight: FontWeight.w600)),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'student', label: Text('Étudiant')),
              ButtonSegment(value: 'merchant', label: Text('Commerçant')),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: TextFormField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom'), validator: _requis)),
            const SizedBox(width: 12),
            Expanded(child: TextFormField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom'), validator: _requis)),
          ]),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Adresse e-mail'),
            validator: (v) => RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim()) ? null : 'Adresse e-mail invalide.',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _tel, keyboardType: TextInputType.number, maxLength: 8,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Téléphone (8 chiffres)', counterText: ''),
            validator: (v) => RegExp(r'^\d{8}$').hasMatch((v ?? '').trim()) ? null : 'Le téléphone doit contenir 8 chiffres.',
          ),
          if (_role == 'student') ...[
            const SizedBox(height: 14),
            TextFormField(controller: _etab, decoration: const InputDecoration(labelText: 'Établissement')),
          ],
          const SizedBox(height: 14),
          TextFormField(controller: _mdp, obscureText: true, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Mot de passe'), validator: _verifierMdp),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmation, obscureText: true, decoration: const InputDecoration(labelText: 'Confirmation'),
            validator: (v) => v == _mdp.text ? null : 'Les deux mots de passe ne sont pas identiques.',
          ),
          const SizedBox(height: 10),
          _forceMdp(),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _cgu,
            onChanged: (v) => setState(() => _cgu = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('J\'accepte les conditions d\'utilisation et la politique de confidentialité de CampusSave.'),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _envoi ? null : _valider, child: Text(_envoi ? 'Création du compte…' : 'S\'inscrire')),
        ]),
      ),
    );
  }
}
