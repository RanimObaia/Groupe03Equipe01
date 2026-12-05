// Éléments communs aux espaces commerçant et administrateur (chargement, cartes de chiffres, confirmation).
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/session.dart';
import '../theme.dart';
import 'communs.dart';

typedef Json = Map<String, dynamic>;

// Charge des données, affiche un cercle d'attente, l'erreur (avec « Réessayer ») ou le contenu.
// Le builder reçoit une fonction « recharger » à appeler après une action (ex. valider un commerce).
class Chargeur<T> extends StatefulWidget {
  const Chargeur({super.key, required this.charger, required this.builder});
  final Future<T> Function() charger;
  final Widget Function(BuildContext context, T donnees, Future<void> Function() recharger) builder;

  @override
  State<Chargeur<T>> createState() => _ChargeurState<T>();
}

class _ChargeurState<T> extends State<Chargeur<T>> {
  late Future<T> _futur = widget.charger();

  Future<void> _recharger() async {
    final nouveau = widget.charger();
    setState(() { _futur = nouveau; });
    try {
      await nouveau;
    } catch (_) {/* l'erreur s'affiche dans le FutureBuilder */}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _futur,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  MessageErreur('${snap.error}'),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _recharger, child: const Text('Réessayer')),
                ]),
              ),
            );
          }
          return RefreshIndicator(onRefresh: _recharger, child: widget.builder(context, snap.data as T, _recharger));
        },
      );
}

// Carte « chiffre clé » du tableau de bord
class CarteStat extends StatelessWidget {
  const CarteStat({super.key, required this.libelle, required this.valeur, this.note});
  final String libelle;
  final String valeur;
  final String? note;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(libelle, style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(valeur, style: styleTitre(context, taille: 26))),
            if (note != null) Text(note!, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
        ),
      );
}

// Grille de 2 colonnes de cartes de chiffres
class GrilleStats extends StatelessWidget {
  const GrilleStats({super.key, required this.cartes});
  final List<CarteStat> cartes;

  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.45,
        children: cartes,
      );
}

Future<bool> confirmer(BuildContext context, String titreBoite, String message, {String action = 'Confirmer'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(titreBoite),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
      ],
    ),
  );
  return r ?? false;
}

void messageRapide(BuildContext context, String texte, {bool erreur = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texte), backgroundColor: erreur ? C.harissa : null));
}

String libelleRole(String r) => switch (r) {
      'student' => 'Étudiant',
      'merchant' => 'Commerçant',
      'admin' => 'Administrateur',
      _ => r,
    };

String libelleCategorie(String c) => switch (c) {
      'BOULANGERIE' => 'Boulangerie',
      'PATISSERIE' => 'Pâtisserie',
      'BOISSONS' => 'Boissons',
      'PLATS' => 'Plats',
      _ => c,
    };

String libelleTypeCommerce(String t) => switch (t) {
      'RESTAURANT' => 'Restaurant',
      'CAFETERIA' => 'Cafétéria',
      'BOULANGERIE' => 'Boulangerie',
      'PATISSERIE' => 'Pâtisserie',
      _ => t,
    };

// Pastille de statut d'une offre ou d'un commerce
class PastilleEtat extends StatelessWidget {
  const PastilleEtat(this.statut, {super.key});
  final String statut;
  @override
  Widget build(BuildContext context) {
    final (texte, fond, couleur) = switch (statut) {
      'ACTIVE' => ('En ligne', C.vertPale, C.vert),
      'VALIDE' => ('Validé', C.vertPale, C.vert),
      'EN_ATTENTE' => ('En attente', C.blePale, C.ble),
      'EPUISEE' => ('Épuisée', C.blePale, C.ble),
      'EXPIREE' => ('Expirée', C.sable, C.gris),
      'RETIREE' => ('Retirée', C.harissaPale, C.harissa),
      'REFUSE' => ('Refusé', C.harissaPale, C.harissa),
      _ => (statut, C.sable, C.gris),
    };
    return Pastille(texte, fond: fond, couleur: couleur);
  }
}

// Bandeau d'information en haut d'un écran (ex. commerce en attente de validation)
class Bandeau extends StatelessWidget {
  const Bandeau({super.key, required this.texte, this.icone = Icons.info_outline, this.fond = C.blePale, this.couleur = C.ble});
  final String texte;
  final IconData icone;
  final Color fond;
  final Color couleur;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: fond,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Icon(icone, color: couleur, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texte, style: TextStyle(color: couleur, fontWeight: FontWeight.w600, fontSize: 13))),
        ]),
      );
}

// Bouton « compte » de la barre du haut : initiales ; ouvre une feuille avec
// le nom, l'e-mail, le rôle, le thème et la déconnexion (avec confirmation).
class BoutonCompte extends StatelessWidget {
  const BoutonCompte({super.key, this.sousTitre});
  final String? sousTitre; // ex. le nom du commerce

  static String _initiales(String prenom, String nom, String email) {
    final i = '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}'.toUpperCase();
    return i.isNotEmpty ? i : (email.isNotEmpty ? email[0].toUpperCase() : '?');
  }

  Future<void> _ouvrir(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (feuille) {
          final s = feuille.watch<Session>();
          final u = s.utilisateur;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: C.pin,
                    child: Text(_initiales(u?.prenom ?? '', u?.nom ?? '', u?.email ?? ''), style: const TextStyle(color: C.creme, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${u?.prenom ?? ''} ${u?.nom ?? ''}'.trim(), style: styleTitre(feuille, taille: 20)),
                      Text(u?.email ?? '', style: TextStyle(color: Theme.of(feuille).hintColor)),
                    ]),
                  ),
                  Pastille(libelleRole(u?.role ?? '')),
                ]),
                if (sousTitre != null && sousTitre!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Icon(Icons.storefront_outlined, size: 18, color: Theme.of(feuille).hintColor),
                    const SizedBox(width: 8),
                    Expanded(child: Text(sousTitre!)),
                  ]),
                ],
                const SizedBox(height: 8),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.contrast),
                  title: const Text('Thème'),
                  trailing: DropdownButton<ThemeMode>(
                    value: s.theme,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: ThemeMode.system, child: Text('Système')),
                      DropdownMenuItem(value: ThemeMode.light, child: Text('Clair')),
                      DropdownMenuItem(value: ThemeMode.dark, child: Text('Sombre')),
                    ],
                    onChanged: (m) => s.changerTheme(m ?? ThemeMode.system),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout, color: C.harissa),
                  title: const Text('Se déconnecter', style: TextStyle(color: C.harissa, fontWeight: FontWeight.w600)),
                  onTap: () async {
                    final session = feuille.read<Session>();
                    final ok = await confirmer(feuille, 'Se déconnecter ?', 'Tu devras saisir à nouveau ton e-mail et ton mot de passe.', action: 'Se déconnecter');
                    if (!ok || !feuille.mounted) return;
                    Navigator.pop(feuille);
                    await session.deconnexion();
                  },
                ),
              ]),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final u = context.watch<Session>().utilisateur;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: IconButton(
        tooltip: 'Mon compte',
        onPressed: () => _ouvrir(context),
        icon: CircleAvatar(
          radius: 16,
          backgroundColor: C.pin,
          child: Text(_initiales(u?.prenom ?? '', u?.nom ?? '', u?.email ?? ''), style: const TextStyle(color: C.creme, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}