// Espace commerçant de l'application mobile :
//   1. Retrait : scanner le QR code de l'étudiant, ou saisir le code CS-… affiché dessous
//   2. Commandes : à préparer / prêtes / remises, mises à jour toutes les 30 secondes
//   3. Mes offres : publier, modifier, republier (copie), retirer
//   4. Tableau de bord : chiffres du jour et fiche du commerce
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../services/api_pro.dart';
import '../services/format.dart';
import '../theme.dart';
import '../widgets/communs.dart';
import '../widgets/pro.dart';
import 'scanner.dart';

final _api = ApiPro.instance;

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
int _millimes(dynamic v) => v is num ? v.toInt() : 0;

String _articles(Json c) => (c['lignes'] as List? ?? []).map((l) => '${l['quantite']} × ${l['titre']}').join(' · ');

String _creneau(Json c) {
  final debut = _date(c['heureDebutRecuperation']);
  final fin = _date(c['heureFinRecuperation']);
  if (debut == null || fin == null) return '';
  return 'Retrait ${heure(debut)} – ${heure(fin)}';
}

class EspaceCommercant extends StatefulWidget {
  const EspaceCommercant({super.key});
  @override
  State<EspaceCommercant> createState() => _EspaceCommercantState();
}

class _EspaceCommercantState extends State<EspaceCommercant> {
  int _onglet = 0;
  Json? _commerce;
  bool _commerceCharge = false;
  int _aPreparer = 0; // commandes payées à préparer : pastille sur l'onglet Commandes

  static const _titres = ['Valider un retrait', 'Commandes', 'Mes offres', 'Tableau de bord'];

  @override
  void initState() {
    super.initState();
    _chargerCommerce();
  }

  Future<void> _chargerCommerce() async {
    try {
      final c = await _api.monCommerce();
      if (mounted) setState(() { _commerce = c; _commerceCharge = true; });
    } catch (_) {
      if (mounted) setState(() => _commerceCharge = true);
    }
  }

  bool get _valide => _commerce?['statutValidation'] == 'VALIDE';

  Widget? get _bandeau {
    if (!_commerceCharge) return null;
    if (_commerce == null) {
      return const Bandeau(texte: "Aucun commerce n'est lié à ce compte. Enregistrez-le depuis le site CampusSave.");
    }
    return switch ('${_commerce!['statutValidation']}') {
      'EN_ATTENTE' => const Bandeau(texte: "Votre commerce est en attente de validation : vous pourrez publier des offres dès qu'il sera validé."),
      'REFUSE' => const Bandeau(
          texte: 'Votre commerce a été refusé. Modifiez ses informations sur le site pour une nouvelle demande.',
          icone: Icons.block,
          fond: C.harissaPale,
          couleur: C.harissa,
        ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final nom = _commerce?['nom']?.toString();
    final bandeau = _bandeau;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_titres[_onglet]),
          if (nom != null) Text(nom, style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor)),
        ]),
        actions: [BoutonCompte(sousTitre: nom)],
      ),
      body: Column(children: [
        if (bandeau != null) bandeau,
        Expanded(
          child: IndexedStack(index: _onglet, children: [
            const _ValiderRetrait(),
            _Commandes(onCompte: (n) { if (mounted && n != _aPreparer) setState(() => _aPreparer = n); }),
            _MesOffres(peutPublier: _valide, commerceCharge: _commerceCharge),
            _TableauCommercant(commerce: _commerce),
          ]),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _onglet,
        onDestinationSelected: (i) => setState(() => _onglet = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.qr_code_2), label: 'Retrait'),
          NavigationDestination(
            icon: Badge(isLabelVisible: _aPreparer > 0, label: Text('$_aPreparer'), child: const Icon(Icons.receipt_long_outlined)),
            label: 'Commandes',
          ),
          const NavigationDestination(icon: Icon(Icons.local_offer_outlined), label: 'Offres'),
          const NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Tableau'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Valider un retrait : saisie du code affiché sous le QR code de l'étudiant
// ---------------------------------------------------------------------------
class _ValiderRetrait extends StatefulWidget {
  const _ValiderRetrait();
  @override
  State<_ValiderRetrait> createState() => _ValiderRetraitState();
}

class _ValiderRetraitState extends State<_ValiderRetrait> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _envoi = false;
  String _erreur = '';
  Json? _resultat;

  // « cs7kq3px » ou « CS 7KQ3PX » -> « CS-7KQ3PX »
  static String _normaliser(String brut) {
    final t = brut.trim().toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (t.isEmpty) return '';
    return t.startsWith('CS') ? 'CS-${t.substring(2)}' : 'CS-$t';
  }

  Future<void> _valider() async {
    final code = _normaliser(_code.text);
    if (code.length < 5) {
      setState(() => _erreur = 'Saisis le code affiché sous le QR code (ex. CS-7KQ3PX).');
      return;
    }
    setState(() { _envoi = true; _erreur = ''; _resultat = null; });
    try {
      final r = await _api.validerRetrait(code);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() { _resultat = r; _code.clear(); _envoi = false; });
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() { _erreur = '$e'; _envoi = false; });
      _focus.requestFocus();
    }
  }

  Future<void> _scanner() async {
    final code = await EcranScanner.ouvrir(context);
    if (code == null || !mounted) return; // annulé : le commerçant peut saisir le code
    _code.text = code;
    await _valider();
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gris = Theme.of(context).hintColor;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton.icon(
              onPressed: _envoi ? null : _scanner,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              icon: const Icon(Icons.qr_code_scanner, size: 28),
              label: const Text('Scanner le QR code', style: TextStyle(fontSize: 17)),
            ),
            const SizedBox(height: 18),
            Row(children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('ou saisir le code affiché sous le QR', style: TextStyle(color: gris, fontSize: 13)),
              ),
              const Expanded(child: Divider()),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              focusNode: _focus,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              autocorrect: false,
              enableSuggestions: false,
              style: styleTitre(context, taille: 26).copyWith(letterSpacing: 2),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 -]')), LengthLimitingTextInputFormatter(12)],
              decoration: const InputDecoration(hintText: 'CS-7KQ3PX'),
              onChanged: (_) { if (_erreur.isNotEmpty || _resultat != null) setState(() { _erreur = ''; _resultat = null; }); },
              onSubmitted: (_) => _valider(),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _envoi ? null : _valider,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              icon: _envoi
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check_circle_outline),
              label: Text(_envoi ? 'Vérification…' : 'Valider le retrait'),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      if (_erreur.isNotEmpty) MessageErreur(_erreur),
      if (_resultat != null) _CarteRemise(commande: _resultat!),
      if (_erreur.isEmpty && _resultat == null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            "Le code n'est valable qu'une fois : une commande remise ne peut pas être validée deux fois.",
            style: TextStyle(color: gris, fontSize: 13),
          ),
        ),
    ]);
  }
}

// Ce que le commerçant doit remettre, après validation
class _CarteRemise extends StatelessWidget {
  const _CarteRemise({required this.commande});
  final Json commande;

  @override
  Widget build(BuildContext context) {
    final lignes = (commande['lignes'] as List? ?? []);
    return Card(
      color: C.vertPale,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.check_circle, color: C.vert, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Commande ${commande['code']} remise', style: styleTitre(context, taille: 20).copyWith(color: C.encre)),
            ),
          ]),
          const SizedBox(height: 12),
          const Text('À remettre :', style: TextStyle(color: C.encre, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final l in lignes)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: C.vert, borderRadius: BorderRadius.circular(8)),
                  child: Text('× ${l['quantite']}', style: const TextStyle(color: C.creme, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text('${l['titre']}', style: const TextStyle(color: C.encre, fontSize: 16))),
              ]),
            ),
          const Divider(height: 22),
          Row(children: [
            const Text('Total payé en ligne', style: TextStyle(color: C.encre)),
            const Spacer(),
            Text(dt(_millimes(commande['montantTotal'])), style: const TextStyle(color: C.encre, fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Commandes reçues : à préparer / prêtes / remises
// ---------------------------------------------------------------------------
class _Commandes extends StatefulWidget {
  const _Commandes({required this.onCompte});
  final ValueChanged<int> onCompte;
  @override
  State<_Commandes> createState() => _CommandesState();
}

class _CommandesState extends State<_Commandes> {
  static const _filtres = {'PAYEE': 'À préparer', 'PRETE': 'Prêtes', 'RECUPEREE': 'Remises'};

  List<Json>? _liste;
  String _erreur = '';
  String _filtre = 'PAYEE';
  String? _enCours;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    _charger();
    // Nouvelles commandes visibles sans rien toucher
    _minuteur = Timer.periodic(const Duration(seconds: 30), (_) => _charger(silencieux: true));
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Future<void> _charger({bool silencieux = false}) async {
    try {
      final l = await _api.commandes();
      if (!mounted) return;
      setState(() { _liste = l; _erreur = ''; });
      widget.onCompte(l.where((c) => c['statut'] == 'PAYEE').length);
    } catch (e) {
      if (mounted && !silencieux) setState(() => _erreur = '$e');
    }
  }

  Future<void> _prete(Json c) async {
    setState(() => _enCours = c['id'].toString());
    try {
      await _api.marquerPrete(c['id'].toString());
      await _charger();
      if (mounted) messageRapide(context, 'Commande ${c['code']} prête.');
    } catch (e) {
      if (mounted) messageRapide(context, '$e', erreur: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  // L'étudiant est au comptoir et donne son code de vive voix
  Future<void> _remettre(Json c) async {
    final ok = await confirmer(context, 'Remettre la commande ${c['code']} ?', 'À remettre : ${_articles(c)}.\nVérifiez le code sur le téléphone de l\'étudiant.', action: 'Remettre');
    if (!ok || !mounted) return;
    setState(() => _enCours = c['id'].toString());
    try {
      await _api.validerRetrait('${c['code']}');
      await _charger();
      if (mounted) messageRapide(context, 'Commande ${c['code']} remise.');
    } catch (e) {
      if (mounted) messageRapide(context, '$e', erreur: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_liste == null && _erreur.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_liste == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            MessageErreur(_erreur),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _charger, child: const Text('Réessayer')),
          ]),
        ),
      );
    }
    final toutes = _liste!;
    final visibles = toutes.where((c) => c['statut'] == _filtre).toList();
    // À préparer : la plus ancienne d'abord (premier arrivé, premier servi)
    if (_filtre == 'PAYEE') visibles.sort((a, b) => '${a['dateCommande']}'.compareTo('${b['dateCommande']}'));

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(spacing: 8, children: [
            for (final e in _filtres.entries)
              ChoiceChip(
                label: Text('${e.value} (${toutes.where((c) => c['statut'] == e.key).length})'),
                selected: _filtre == e.key,
                onSelected: (_) => setState(() => _filtre = e.key),
              ),
          ]),
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _charger,
          child: visibles.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 70),
                  Vide(
                    texte: switch (_filtre) {
                      'PAYEE' => 'Aucune commande à préparer.\nLes nouvelles commandes apparaissent ici automatiquement.',
                      'PRETE' => 'Aucune commande prête.',
                      _ => 'Aucune commande remise.',
                    },
                    icone: Icons.receipt_long_outlined,
                  ),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: visibles.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _carte(context, visibles[i]),
                ),
        ),
      ),
    ]);
  }

  Widget _carte(BuildContext context, Json c) {
    final gris = Theme.of(context).hintColor;
    final occupe = _enCours == c['id'].toString();
    final creneau = _creneau(c);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${c['code']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 0.5)),
            const Spacer(),
            BadgeStatut('${c['statut']}'),
          ]),
          const SizedBox(height: 8),
          for (final l in (c['lignes'] as List? ?? []))
            Text('${l['quantite']} × ${l['titre']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 12, runSpacing: 2, children: [
            if (creneau.isNotEmpty) Text(creneau, style: const TextStyle(color: C.vert, fontWeight: FontWeight.w700, fontSize: 13)),
            Text('Commandée à ${heure(_date(c['dateCommande']))}', style: TextStyle(color: gris, fontSize: 13)),
            Text(dt(_millimes(c['montantTotal'])), style: TextStyle(color: gris, fontSize: 13)),
          ]),
          if (c['emailEtudiant'] != null) Text('${c['emailEtudiant']}', style: TextStyle(color: gris, fontSize: 12)),
          if (c['statut'] == 'PAYEE' || c['statut'] == 'PRETE') ...[
            const SizedBox(height: 10),
            Row(children: [
              if (c['statut'] == 'PAYEE')
                FilledButton.icon(
                  onPressed: occupe ? null : () => _prete(c),
                  icon: const Icon(Icons.done),
                  label: const Text('Marquer prête'),
                ),
              if (c['statut'] == 'PAYEE') const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: occupe ? null : () => _remettre(c),
                icon: const Icon(Icons.handshake_outlined),
                label: const Text('Remettre'),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Mes offres : liste, publier, modifier, republier, retirer
// ---------------------------------------------------------------------------
class _MesOffres extends StatefulWidget {
  const _MesOffres({required this.peutPublier, required this.commerceCharge});
  final bool peutPublier;
  final bool commerceCharge;
  @override
  State<_MesOffres> createState() => _MesOffresState();
}

class _MesOffresState extends State<_MesOffres> {
  Key _cle = UniqueKey();

  // Ordre d'affichage : en ligne, puis épuisées, expirées, retirées
  static const _ordre = {'ACTIVE': 0, 'EPUISEE': 1, 'EXPIREE': 2, 'RETIREE': 3};

  Future<void> _ouvrirFormulaire({Json? offre, bool copie = false}) async {
    if ((offre == null || copie) && !widget.peutPublier) {
      messageRapide(context, 'Votre commerce doit être validé pour publier des offres.', erreur: true);
      return;
    }
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => FormulaireOffre(offre: offre, copie: copie)));
    if (ok == true && mounted) {
      setState(() => _cle = UniqueKey());
      messageRapide(context, offre == null || copie ? 'Offre publiée.' : 'Offre modifiée.');
    }
  }

  Future<void> _retirer(Json o) async {
    if (!await confirmer(context, "Retirer l'offre ?", '« ${o['titre']} » ne sera plus visible par les étudiants. Les commandes déjà payées restent valables.', action: 'Retirer')) return;
    try {
      await _api.retirerOffre(o['id'].toString());
      if (mounted) {
        setState(() => _cle = UniqueKey());
        messageRapide(context, 'Offre retirée.');
      }
    } catch (e) {
      if (mounted) messageRapide(context, '$e', erreur: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: widget.commerceCharge
            ? FloatingActionButton.extended(
                onPressed: () => _ouvrirFormulaire(),
                backgroundColor: widget.peutPublier ? null : C.sable,
                foregroundColor: widget.peutPublier ? null : C.gris,
                icon: const Icon(Icons.add),
                label: const Text('Publier'),
              )
            : null,
        body: Chargeur<List<Json>>(
          key: _cle,
          charger: _api.mesOffres,
          builder: (context, brute, recharger) {
            if (brute.isEmpty) {
              return ListView(children: const [
                SizedBox(height: 80),
                Vide(texte: 'Aucune offre publiée.\nAppuyez sur « Publier » pour mettre vos invendus en ligne.', icone: Icons.local_offer_outlined),
              ]);
            }
            final liste = [...brute]..sort((a, b) => (_ordre['${a['statut']}'] ?? 9).compareTo(_ordre['${b['statut']}'] ?? 9));
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: liste.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _carte(context, liste[i]),
            );
          },
        ),
      );

  Widget _carte(BuildContext context, Json o) {
    final statut = '${o['statut']}';
    final gris = Theme.of(context).hintColor;
    final prixInitial = _millimes(o['prixInitial']);
    final prixReduit = _millimes(o['prixReduit']);
    final actif = statut != 'RETIREE';
    return Opacity(
      opacity: actif ? 1 : 0.6,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Cloche(categorie: '${o['categorie']}', photoUrl: o['photoUrl']?.toString(), largeur: 58, hauteur: 66, remise: reduction(prixInitial, prixReduit)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${o['titre']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    PastilleEtat(statut),
                  ]),
                  const SizedBox(height: 4),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text(dt(prixReduit), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 6),
                    Text(dt(prixInitial), style: TextStyle(color: gris, decoration: TextDecoration.lineThrough, fontSize: 12)),
                    const Spacer(),
                    Text('Stock : ${o['quantiteDisponible'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 2),
                  Text(
                    'Retrait ${dateHeure(_date(o['heureDebutRecuperation']))} → ${heure(_date(o['heureFinRecuperation']))}',
                    style: TextStyle(color: gris, fontSize: 12),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 4, children: [
              if (actif) TextButton.icon(onPressed: () => _ouvrirFormulaire(offre: o), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Modifier')),
              TextButton.icon(
                onPressed: () => _ouvrirFormulaire(offre: o, copie: true),
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: const Text('Republier'),
              ),
              if (actif)
                TextButton.icon(
                  onPressed: () => _retirer(o),
                  style: TextButton.styleFrom(foregroundColor: C.harissa),
                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                  label: const Text('Retirer'),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

// Création, modification ou copie d'une offre (mêmes règles que le site : prix réduit < prix initial,
// stock >= 0, fin > début). « Republier » : copie d'une offre, avec les heures reportées au prochain jour à venir.
class FormulaireOffre extends StatefulWidget {
  const FormulaireOffre({super.key, this.offre, this.copie = false});
  final Json? offre;
  final bool copie;
  @override
  State<FormulaireOffre> createState() => _FormulaireOffreState();
}

class _FormulaireOffreState extends State<FormulaireOffre> {
  static const _categories = ['BOULANGERIE', 'PLATS', 'PATISSERIE', 'BOISSONS'];
  static const _regimes = {'VEGETARIEN': 'Végétarien', 'VEGAN': 'Vegan', 'SANS_GLUTEN': 'Sans gluten', 'SANS_LACTOSE': 'Sans lactose', 'FAIT_MAISON': 'Fait maison'};

  bool get _creation => widget.offre == null || widget.copie;

  late final _titre = TextEditingController(text: widget.offre?['titre']?.toString() ?? '');
  late final _description = TextEditingController(text: widget.offre?['description']?.toString() ?? '');
  late final _quantite = TextEditingController(text: '${widget.copie ? 1 : (widget.offre?['quantiteDisponible'] ?? 1)}');
  late final _prixInitial = TextEditingController(text: widget.offre == null ? '' : _enDt(widget.offre!['prixInitial']));
  late final _prixReduit = TextEditingController(text: widget.offre == null ? '' : _enDt(widget.offre!['prixReduit']));
  late final _photo = TextEditingController(text: widget.offre?['photoUrl']?.toString() ?? '');
  late String _categorie = _categories.contains(widget.offre?['categorie']) ? widget.offre!['categorie'] as String : 'PLATS';
  late final Set<String> _choix = {...List<String>.from(widget.offre?['regimes'] ?? const <String>[])};
  late bool _recurrente = widget.offre?['recurrente'] == true;
  late DateTime? _debut;
  late DateTime? _fin;
  String _erreur = '';
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    final debut = _date(widget.offre?['heureDebutRecuperation'])?.toLocal();
    final fin = _date(widget.offre?['heureFinRecuperation'])?.toLocal();
    _debut = debut;
    _fin = fin;
    if (widget.copie && debut != null && fin != null) {
      // Mêmes heures, au premier jour où la fin n'est pas encore passée
      final maintenant = DateTime.now();
      DateTime d = debut;
      DateTime f = fin;
      while (!f.isAfter(maintenant)) {
        d = d.add(const Duration(days: 1));
        f = f.add(const Duration(days: 1));
      }
      _debut = d;
      _fin = f;
    }
  }

  // 4500 millimes -> « 4,5 »
  static String _enDt(dynamic millimes) {
    final v = _millimes(millimes) / 1000;
    final t = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
    return t.replaceAll('.', ',');
  }

  // « 4,5 » ou « 4.500 » -> millimes
  int? _enMillimes(String texte) {
    final v = double.tryParse(texte.trim().replaceAll(',', '.'));
    return v == null ? null : (v * 1000).round();
  }

  Future<DateTime?> _choisirDate(DateTime? actuelle) async {
    final base = actuelle ?? DateTime.now().add(const Duration(hours: 1));
    final aujourdhui = DateTime.now();
    final jour = await showDatePicker(
      context: context,
      initialDate: base.isBefore(aujourdhui) ? aujourdhui : base,
      firstDate: DateTime(aujourdhui.year, aujourdhui.month, aujourdhui.day),
      lastDate: aujourdhui.add(const Duration(days: 60)),
    );
    if (jour == null || !mounted) return null;
    final h = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (h == null) return null;
    return DateTime(jour.year, jour.month, jour.day, h.hour, h.minute);
  }

  Future<void> _enregistrer() async {
    final prixInitial = _enMillimes(_prixInitial.text);
    final prixReduit = _enMillimes(_prixReduit.text);
    final quantite = int.tryParse(_quantite.text.trim());
    final photo = _photo.text.trim();
    String? probleme;
    if (_titre.text.trim().isEmpty) {
      probleme = 'Le titre est obligatoire.';
    } else if (prixInitial == null || prixReduit == null || prixReduit <= 0 || prixReduit >= prixInitial) {
      probleme = 'Le prix réduit doit être positif et inférieur au prix initial.';
    } else if (quantite == null || quantite < 0) {
      probleme = 'La quantité doit être un entier positif ou nul.';
    } else if (_debut == null || _fin == null) {
      probleme = 'Choisissez le début et la fin du retrait.';
    } else if (!_fin!.isAfter(_debut!)) {
      probleme = "L'heure de fin doit suivre l'heure de début.";
    } else if (_creation && !_fin!.isAfter(DateTime.now())) {
      probleme = "La fin du retrait est déjà passée.";
    } else if (photo.isNotEmpty && !RegExp(r'^(https://\S+|/photos/[\w-]+\.(jpe?g|png|webp))$', caseSensitive: false).hasMatch(photo)) {
      probleme = 'La photo doit être une adresse https:// ou une photo du site (/photos/…).';
    }
    if (probleme != null) {
      setState(() => _erreur = probleme!);
      return;
    }
    final data = <String, dynamic>{
      'titre': _titre.text.trim(),
      'description': _description.text.trim(),
      'categorie': _categorie,
      'prixInitial': prixInitial,
      'prixReduit': prixReduit,
      'quantiteDisponible': quantite,
      'heureDebutRecuperation': _debut!.toUtc().toIso8601String(),
      'heureFinRecuperation': _fin!.toUtc().toIso8601String(),
      'regimes': _choix.toList(),
      'recurrente': _recurrente,
      if (photo.isNotEmpty) 'photoUrl': photo,
    };
    setState(() { _envoi = true; _erreur = ''; });
    try {
      if (_creation) {
        await _api.creerOffre(data);
      } else {
        await _api.modifierOffre(widget.offre!['id'].toString(), data);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _erreur = '$e'; _envoi = false; });
    }
  }

  @override
  void dispose() {
    for (final c in [_titre, _description, _quantite, _prixInitial, _prixReduit, _photo]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _champDate(String libelle, DateTime? valeur, ValueChanged<DateTime> choisi) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), alignment: Alignment.centerLeft),
        onPressed: () async {
          final d = await _choisirDate(valeur);
          if (d != null) choisi(d);
        },
        icon: const Icon(Icons.schedule),
        label: Text(valeur == null ? libelle : '$libelle : ${dateHeure(valeur)}'),
      );

  @override
  Widget build(BuildContext context) {
    final prixInitial = _enMillimes(_prixInitial.text);
    final prixReduit = _enMillimes(_prixReduit.text);
    final remise = prixInitial != null && prixReduit != null && prixReduit > 0 && prixReduit < prixInitial ? reduction(prixInitial, prixReduit) : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.copie ? "Republier l'offre" : (widget.offre == null ? 'Publier une offre' : "Modifier l'offre"))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (widget.copie) ...[
          const Bandeau(texte: 'Copie de votre offre : vérifiez la quantité et les heures de retrait, puis publiez.'),
          const SizedBox(height: 14),
        ],
        if (_erreur.isNotEmpty) ...[MessageErreur(_erreur), const SizedBox(height: 14)],
        TextField(controller: _titre, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Titre'), maxLength: 100),
        TextField(controller: _description, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Description (facultatif)'), maxLines: 3, maxLength: 500),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _categorie,
          decoration: const InputDecoration(labelText: 'Catégorie'),
          items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(libelleCategorie(c)))],
          onChanged: (v) => setState(() => _categorie = v ?? _categorie),
        ),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _prixInitial,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Prix initial (DT)'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _prixReduit,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Prix réduit (DT)', helperText: remise == null ? null : 'Réduction de $remise %'),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: _quantite,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Quantité disponible'),
        ),
        const SizedBox(height: 14),
        _champDate('Début du retrait', _debut, (d) => setState(() => _debut = d)),
        const SizedBox(height: 8),
        _champDate('Fin du retrait', _fin, (d) => setState(() => _fin = d)),
        const SizedBox(height: 14),
        TextField(
          controller: _photo,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Photo (facultatif)', hintText: 'https://… ou /photos/…'),
        ),
        const SizedBox(height: 14),
        const Text('Préférences alimentaires', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final e in _regimes.entries)
            FilterChip(
              label: Text(e.value),
              selected: _choix.contains(e.key),
              onSelected: (v) => setState(() => v ? _choix.add(e.key) : _choix.remove(e.key)),
            ),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Republier chaque jour'),
          subtitle: const Text('Mêmes heures, même quantité'),
          value: _recurrente,
          onChanged: (v) => setState(() => _recurrente = v),
        ),
        const SizedBox(height: 10),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _envoi ? null : _enregistrer,
          child: Text(_envoi ? 'Enregistrement…' : (_creation ? 'Publier' : 'Enregistrer')),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Tableau de bord : chiffres et fiche du commerce
// ---------------------------------------------------------------------------
class _TableauCommercant extends StatelessWidget {
  const _TableauCommercant({required this.commerce});
  final Json? commerce;

  @override
  Widget build(BuildContext context) => Chargeur<Json>(
        charger: _api.statsCommercant,
        builder: (context, s, recharger) {
          final kg = s['kgSauves'];
          final gris = Theme.of(context).hintColor;
          return ListView(padding: const EdgeInsets.all(16), children: [
            GrilleStats(cartes: [
              CarteStat(libelle: 'Offres en ligne', valeur: '${s['offresActives'] ?? 0}'),
              CarteStat(libelle: 'Commandes du jour', valeur: '${s['commandesDuJour'] ?? 0}', note: "payées aujourd'hui"),
              CarteStat(libelle: "Chiffre d'affaires", valeur: dt(_millimes(s['chiffreAffaires'])), note: "aujourd'hui"),
              CarteStat(libelle: 'Repas sauvés', valeur: '${s['repasSauves'] ?? 0}', note: kg != null && kg != 0 ? 'ce mois-ci, ≈ $kg kg' : 'ce mois-ci'),
            ]),
            if (commerce != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${commerce!['nom']}', style: styleTitre(context, taille: 20))),
                      PastilleEtat('${commerce!['statutValidation']}'),
                    ]),
                    const SizedBox(height: 4),
                    Text(libelleTypeCommerce('${commerce!['type']}'), style: const TextStyle(color: C.vert, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    _ligne(Icons.place_outlined, '${commerce!['adresse'] ?? '—'}', gris),
                    if (commerce!['horairesOuverture'] != null) _ligne(Icons.schedule, '${commerce!['horairesOuverture']}', gris),
                    if (commerce!['telephone'] != null) _ligne(Icons.call_outlined, '${commerce!['telephone']}', gris),
                    const SizedBox(height: 6),
                    Text('Pour modifier ces informations, utilisez « Mon commerce » sur le site.', style: TextStyle(color: gris, fontSize: 12)),
                  ]),
                ),
              ),
            ],
          ]);
        },
      );

  Widget _ligne(IconData icone, String texte, Color gris) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icone, size: 18, color: gris),
          const SizedBox(width: 8),
          Expanded(child: Text(texte)),
        ]),
      );
}