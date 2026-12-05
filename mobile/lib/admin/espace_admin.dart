// Espace administrateur de l'application mobile :
//   1. Commerces : valider ou refuser les demandes (pastille = nombre en attente)
//   2. Utilisateurs : rechercher, suspendre ou réactiver un compte
//   3. Tableau de bord : chiffres de la plateforme
import 'package:material_ui/material_ui.dart';

import '../services/api_pro.dart';
import '../services/format.dart';
import '../theme.dart';
import '../widgets/communs.dart';
import '../widgets/pro.dart';

final _api = ApiPro.instance;

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

class EspaceAdmin extends StatefulWidget {
  const EspaceAdmin({super.key});
  @override
  State<EspaceAdmin> createState() => _EspaceAdminState();
}

class _EspaceAdminState extends State<EspaceAdmin> {
  int _onglet = 0;
  int _enAttente = 0;

  static const _titres = ['Commerces', 'Utilisateurs', 'Tableau de bord'];

  @override
  void initState() {
    super.initState();
    _compterEnAttente();
  }

  Future<void> _compterEnAttente() async {
    try {
      final l = await _api.commerces('EN_ATTENTE');
      if (mounted) setState(() => _enAttente = l.length);
    } catch (_) {/* la pastille est un plus : sans réseau, on ne l'affiche pas */}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_titres[_onglet]), actions: const [BoutonCompte()]),
        body: IndexedStack(index: _onglet, children: [
          _Commerces(onDecision: _compterEnAttente),
          const _Utilisateurs(),
          const _TableauAdmin(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _onglet,
          onDestinationSelected: (i) => setState(() => _onglet = i),
          destinations: [
            NavigationDestination(
              icon: Badge(isLabelVisible: _enAttente > 0, label: Text('$_enAttente'), child: const Icon(Icons.storefront_outlined)),
              label: 'Commerces',
            ),
            const NavigationDestination(icon: Icon(Icons.people_outline), label: 'Utilisateurs'),
            const NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Tableau'),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// 1. Commerces : filtre par statut (en attente par défaut), valider ou refuser
// ---------------------------------------------------------------------------
class _Commerces extends StatefulWidget {
  const _Commerces({required this.onDecision});
  final VoidCallback onDecision;
  @override
  State<_Commerces> createState() => _CommercesState();
}

class _CommercesState extends State<_Commerces> {
  static const _filtres = {'EN_ATTENTE': 'En attente', 'VALIDE': 'Validés', 'REFUSE': 'Refusés', '': 'Tous'};

  String _statut = 'EN_ATTENTE';
  String? _enCours;

  Future<void> _decider(Json c, String decision, Future<void> Function() recharger) async {
    final valider = decision == 'VALIDE';
    final ok = await confirmer(
      context,
      valider ? 'Valider « ${c['nom']} » ?' : 'Refuser « ${c['nom']} » ?',
      valider
          ? 'Le commerce apparaîtra aux étudiants et pourra publier des offres.'
          : "Le commerce ne pourra pas publier d'offres. Le commerçant pourra corriger ses informations et refaire une demande.",
      action: valider ? 'Valider' : 'Refuser',
    );
    if (!ok) return;
    setState(() => _enCours = c['id'].toString());
    try {
      await _api.decider(c['id'].toString(), decision);
      await recharger();
      widget.onDecision();
      if (mounted) messageRapide(context, valider ? '« ${c['nom']} » validé.' : '« ${c['nom']} » refusé.');
    } catch (e) {
      if (mounted) messageRapide(context, '$e', erreur: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(spacing: 8, children: [
              for (final e in _filtres.entries)
                ChoiceChip(label: Text(e.value), selected: _statut == e.key, onSelected: (_) => setState(() => _statut = e.key)),
            ]),
          ),
        ),
        Expanded(
          child: Chargeur<List<Json>>(
            key: ValueKey(_statut),
            charger: () => _api.commerces(_statut),
            builder: (context, liste, recharger) {
              if (liste.isEmpty) {
                return ListView(children: [
                  const SizedBox(height: 80),
                  Vide(
                    texte: _statut == 'EN_ATTENTE' ? 'Aucune demande en attente.\nToutes les demandes ont été traitées.' : 'Aucun commerce.',
                    icone: _statut == 'EN_ATTENTE' ? Icons.task_alt : Icons.storefront_outlined,
                  ),
                ]);
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: liste.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _carte(context, liste[i], recharger),
              );
            },
          ),
        ),
      ]);

  Widget _carte(BuildContext context, Json c, Future<void> Function() recharger) {
    final statut = '${c['statutValidation']}';
    final gris = Theme.of(context).hintColor;
    final occupe = _enCours == c['id'].toString();
    final demande = _date(c['dateCreation']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${c['nom']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            PastilleEtat(statut),
          ]),
          const SizedBox(height: 2),
          Text(libelleTypeCommerce('${c['type']}'), style: const TextStyle(color: C.vert, fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 8),
          _ligne(Icons.place_outlined, '${c['adresse'] ?? '—'}', gris),
          if (c['telephone'] != null) _ligne(Icons.call_outlined, '${c['telephone']}', gris),
          if (c['horairesOuverture'] != null) _ligne(Icons.schedule, '${c['horairesOuverture']}', gris),
          if ('${c['description'] ?? ''}'.isNotEmpty) _ligne(Icons.notes, '${c['description']}', gris),
          if (demande != null) Text('Demande du ${dateHeure(demande)}', style: TextStyle(color: gris, fontSize: 12)),
          if (statut == 'EN_ATTENTE') ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: occupe ? null : () => _decider(c, 'VALIDE', recharger),
                  icon: const Icon(Icons.check),
                  label: const Text('Valider'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: occupe ? null : () => _decider(c, 'REFUSE', recharger),
                  style: OutlinedButton.styleFrom(foregroundColor: C.harissa, side: const BorderSide(color: C.harissa, width: 1.5)),
                  icon: const Icon(Icons.close),
                  label: const Text('Refuser'),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _ligne(IconData icone, String texte, Color gris) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icone, size: 17, color: gris),
          const SizedBox(width: 8),
          Expanded(child: Text(texte)),
        ]),
      );
}

// ---------------------------------------------------------------------------
// 2. Utilisateurs : recherche, filtre par rôle, suspendre / réactiver
// ---------------------------------------------------------------------------
class _Utilisateurs extends StatefulWidget {
  const _Utilisateurs();
  @override
  State<_Utilisateurs> createState() => _UtilisateursState();
}

class _UtilisateursState extends State<_Utilisateurs> {
  static const _roles = {'': 'Tous', 'student': 'Étudiants', 'merchant': 'Commerçants', 'admin': 'Admins'};

  final _recherche = TextEditingController();
  String _role = '';
  String _texte = '';
  String? _enCours;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  bool _correspond(Json u) {
    if (_texte.isEmpty) return true;
    final t = _texte.toLowerCase();
    return '${u['prenom'] ?? ''} ${u['nom'] ?? ''} ${u['email'] ?? ''}'.toLowerCase().contains(t);
  }

  Future<void> _basculer(Json u, Future<void> Function() recharger) async {
    final suspendre = u['actif'] != false;
    final nom = '${u['prenom'] ?? ''} ${u['nom'] ?? ''}'.trim();
    final ok = await confirmer(
      context,
      suspendre ? 'Suspendre $nom ?' : 'Réactiver $nom ?',
      suspendre
          ? "La personne est déconnectée tout de suite et ne peut plus se connecter, jusqu'à sa réactivation."
          : 'La personne pourra de nouveau se connecter.',
      action: suspendre ? 'Suspendre' : 'Réactiver',
    );
    if (!ok) return;
    setState(() => _enCours = u['id'].toString());
    try {
      await _api.changerActif(u['id'].toString(), !suspendre);
      await recharger();
      if (mounted) messageRapide(context, suspendre ? 'Compte suspendu.' : 'Compte réactivé.');
    } catch (e) {
      if (mounted) messageRapide(context, '$e', erreur: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: TextField(
            controller: _recherche,
            decoration: InputDecoration(
              hintText: 'Rechercher un nom ou un e-mail',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _texte.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() { _recherche.clear(); _texte = ''; }),
                    ),
            ),
            onChanged: (v) => setState(() => _texte = v.trim()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(spacing: 8, children: [
              for (final e in _roles.entries)
                ChoiceChip(label: Text(e.value), selected: _role == e.key, onSelected: (_) => setState(() => _role = e.key)),
            ]),
          ),
        ),
        Expanded(
          child: Chargeur<List<Json>>(
            key: ValueKey(_role),
            charger: () => _api.utilisateurs(role: _role),
            builder: (context, tous, recharger) {
              final liste = tous.where(_correspond).toList();
              if (liste.isEmpty) {
                return ListView(children: [
                  const SizedBox(height: 80),
                  Vide(texte: _texte.isEmpty ? 'Aucun compte.' : 'Aucun compte ne correspond à « $_texte ».', icone: Icons.person_search_outlined),
                ]);
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: liste.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Text('${liste.length} compte${liste.length > 1 ? 's' : ''}', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13));
                  }
                  return _carte(context, liste[i - 1], recharger);
                },
              );
            },
          ),
        ),
      ]);

  Widget _carte(BuildContext context, Json u, Future<void> Function() recharger) {
    final actif = u['actif'] != false;
    final admin = u['role'] == 'admin';
    final nom = '${u['prenom'] ?? ''} ${u['nom'] ?? ''}'.trim();
    final gris = Theme.of(context).hintColor;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(children: [
          CircleAvatar(
            backgroundColor: actif ? C.vertPale : C.harissaPale,
            child: Icon(
              switch ('${u['role']}') { 'merchant' => Icons.storefront_outlined, 'admin' => Icons.shield_outlined, _ => Icons.school_outlined },
              color: actif ? C.vert : C.harissa,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nom.isEmpty ? '${u['email']}' : nom, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${u['email'] ?? ''}', style: TextStyle(color: gris, fontSize: 13), overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Wrap(spacing: 6, children: [
                Pastille(libelleRole('${u['role']}'), fond: C.sable, couleur: C.gris),
                if (!actif) const Pastille('Suspendu', fond: C.harissaPale, couleur: C.harissa),
              ]),
            ]),
          ),
          if (admin)
            Tooltip(message: 'Un compte administrateur ne peut pas être suspendu', child: Icon(Icons.lock_outline, color: gris))
          else
            Switch(
              value: actif,
              onChanged: _enCours == u['id'].toString() ? null : (_) => _basculer(u, recharger),
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Tableau de bord
// ---------------------------------------------------------------------------
class _TableauAdmin extends StatelessWidget {
  const _TableauAdmin();

  @override
  Widget build(BuildContext context) => Chargeur<Json>(
        charger: _api.statsAdmin,
        builder: (context, s, recharger) => ListView(padding: const EdgeInsets.all(16), children: [
          GrilleStats(cartes: [
            CarteStat(libelle: 'Utilisateurs', valeur: '${s['utilisateurs'] ?? 0}'),
            CarteStat(libelle: 'Commerces validés', valeur: '${s['commercesValides'] ?? 0}', note: '${s['commercesEnAttente'] ?? 0} en attente'),
            CarteStat(libelle: 'Commandes payées', valeur: '${s['commandes'] ?? 0}'),
            CarteStat(libelle: 'Volume des ventes', valeur: dt(s['volume'] is num ? s['volume'] as num : 0)),
            CarteStat(libelle: 'Repas sauvés', valeur: '${s['repasSauves'] ?? 0}'),
            CarteStat(libelle: 'Paiements en ligne', valeur: '${s['paiements'] ?? 0}', note: 'mode test'),
          ]),
        ]),
      );
}