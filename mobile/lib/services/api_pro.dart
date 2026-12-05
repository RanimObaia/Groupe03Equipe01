// Appels de l'espace commerçant et de l'espace administrateur.
// Deux versions comme pour l'étudiant : HTTP (vrai backend, même jeton que l'étudiant) et démo (en mémoire).
import '../config.dart';
import '../widgets/pro.dart';
import 'api.dart';
import 'api_http.dart';

abstract class ApiPro {
  static final ApiPro instance = kUseMock ? ApiProMock() : ApiProHttp();

  // ---------- Commerçant ----------
  Future<Json> validerRetrait(String code); // POST /orders/validate-qr
  Future<List<Json>> commandes(); // GET /orders
  Future<void> marquerPrete(String id); // PATCH /orders/:id/ready
  Future<List<Json>> mesOffres(); // GET /offers?mine=true
  Future<void> creerOffre(Json data); // POST /offers
  Future<void> modifierOffre(String id, Json data); // PUT /offers/:id
  Future<void> retirerOffre(String id); // DELETE /offers/:id
  Future<Json> statsCommercant(); // GET /stats/merchant
  Future<Json?> monCommerce(); // GET /shops/mine (null si le commerçant n'a pas encore de commerce)

  // ---------- Administrateur ----------
  Future<List<Json>> commerces(String statut); // GET /admin/shops?statut=
  Future<void> decider(String id, String decision); // PATCH /admin/shops/:id/validate
  Future<Json> statsAdmin(); // GET /stats/admin
  Future<List<Json>> utilisateurs({String role = ''}); // GET /admin/users?role=
  Future<Json> changerActif(String id, bool actif); // PATCH /admin/users/:id { actif }
}

// ===================== Vrai backend =====================
class ApiProHttp implements ApiPro {
  ApiHttp get _h => CampusApi.instance as ApiHttp;

  Json _m(dynamic v) => Map<String, dynamic>.from(v as Map);
  List<Json> _l(dynamic v) => (v as List).map(_m).toList();

  @override
  Future<Json> validerRetrait(String code) async => _m(await _h.requete('POST', '/orders/validate-qr', corps: {'code': code.trim().toUpperCase()}));

  @override
  Future<List<Json>> commandes() async => _l(await _h.requete('GET', '/orders'));

  @override
  Future<void> marquerPrete(String id) async => _h.requete('PATCH', '/orders/$id/ready');

  @override
  Future<List<Json>> mesOffres() async => _l(await _h.requete('GET', '/offers', params: {'mine': 'true'}));

  @override
  Future<void> creerOffre(Json data) async => _h.requete('POST', '/offers', corps: data);

  @override
  Future<void> modifierOffre(String id, Json data) async => _h.requete('PUT', '/offers/$id', corps: data);

  @override
  Future<void> retirerOffre(String id) async => _h.requete('DELETE', '/offers/$id');

  @override
  Future<Json> statsCommercant() async => _m(await _h.requete('GET', '/stats/merchant'));

  @override
  Future<Json?> monCommerce() async {
    try {
      return _m(await _h.requete('GET', '/shops/mine'));
    } on ApiException catch (e) {
      if (e.code == 'COMMERCE_INTROUVABLE') return null;
      rethrow;
    }
  }

  @override
  Future<List<Json>> commerces(String statut) async =>
      _l(await _h.requete('GET', '/admin/shops', params: statut.isEmpty ? null : {'statut': statut}));

  @override
  Future<void> decider(String id, String decision) async => _h.requete('PATCH', '/admin/shops/$id/validate', corps: {'decision': decision});

  @override
  Future<Json> statsAdmin() async => _m(await _h.requete('GET', '/stats/admin'));

  @override
  Future<List<Json>> utilisateurs({String role = ''}) async =>
      _l(await _h.requete('GET', '/admin/users', params: role.isEmpty ? null : {'role': role}));

  @override
  Future<Json> changerActif(String id, bool actif) async => _m(await _h.requete('PATCH', '/admin/users/$id', corps: {'actif': actif}));
}

// ===================== Mode démo (sans serveur) =====================
class ApiProMock implements ApiPro {
  Future<T> _attendre<T>(T v) => Future.delayed(const Duration(milliseconds: 250), () => v);
  Never _erreur(String code, String message) => throw ApiException(message, code: code);

  int _seq = 10;
  static String _iso(Duration d) => DateTime.now().add(d).toUtc().toIso8601String();

  static String _ilYa(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

  final List<Json> _commandes = [
    {'id': 'c1', 'code': 'CS-7KQ3PX', 'statut': 'PAYEE', 'montantTotal': 3000, 'emailEtudiant': 'yasmine@demo.tn', 'dateCommande': _ilYa(const Duration(minutes: 40)), 'heureDebutRecuperation': _iso(const Duration(minutes: 30)), 'heureFinRecuperation': _iso(const Duration(hours: 3)), 'lignes': [{'titre': 'Capucin + croissant', 'quantite': 2, 'prixUnitaire': 1500}]},
    {'id': 'c3', 'code': 'CS-M4T8RW', 'statut': 'PAYEE', 'montantTotal': 2000, 'emailEtudiant': 'sami@demo.tn', 'dateCommande': _ilYa(const Duration(minutes: 12)), 'heureDebutRecuperation': _iso(const Duration(hours: 1)), 'heureFinRecuperation': _iso(const Duration(hours: 4)), 'lignes': [{'titre': 'Chapati thon-fromage', 'quantite': 1, 'prixUnitaire': 2000}]},
    {'id': 'c4', 'code': 'CS-B2H9ZN', 'statut': 'PRETE', 'montantTotal': 3600, 'emailEtudiant': 'ines@demo.tn', 'dateCommande': _ilYa(const Duration(hours: 1)), 'heureDebutRecuperation': _ilYa(const Duration(minutes: 10)), 'heureFinRecuperation': _iso(const Duration(hours: 2)), 'lignes': [{'titre': 'Jus de fraise (33 cl)', 'quantite': 2, 'prixUnitaire': 1800}]},
    {'id': 'c2', 'code': 'CS-2047', 'statut': 'RECUPEREE', 'montantTotal': 1500, 'emailEtudiant': 'yasmine@demo.tn', 'dateCommande': _ilYa(const Duration(hours: 5)), 'heureDebutRecuperation': _ilYa(const Duration(hours: 4)), 'heureFinRecuperation': _ilYa(const Duration(hours: 2)), 'lignes': [{'titre': 'Capucin + croissant', 'quantite': 1, 'prixUnitaire': 1500}]},
  ];

  final Json _commerce = {
    'id': 'demo-cafe-chez-nous', 'nom': 'Café Chez Nous', 'type': 'CAFETERIA', 'statutValidation': 'VALIDE',
    'adresse': "Avenue Ali Trad, Montfleury, Tunis (en face de l'ESSECT)", 'horairesOuverture': '05:00 - 00:00',
    'description': 'Le café juste en face de la fac : boissons chaudes, jus et petite restauration.',
  };

  final List<Json> _utilisateurs = [
    {'id': 'u1', 'prenom': 'Yasmine', 'nom': 'Ben Ali', 'email': 'yasmine@demo.tn', 'role': 'student', 'actif': true, 'dateInscription': _ilYa(const Duration(days: 3))},
    {'id': 'u2', 'prenom': 'Sami', 'nom': 'Ben Amor', 'email': 'cheznous@demo.tn', 'role': 'merchant', 'actif': true, 'dateInscription': _ilYa(const Duration(days: 6))},
    {'id': 'u3', 'prenom': 'Rim', 'nom': 'Chebbi', 'email': 'layal@demo.tn', 'role': 'merchant', 'actif': true, 'dateInscription': _ilYa(const Duration(days: 8))},
    {'id': 'u4', 'prenom': 'Compte', 'nom': 'Suspendu', 'email': 'suspendu@demo.tn', 'role': 'student', 'actif': false, 'dateInscription': _ilYa(const Duration(days: 10))},
    {'id': 'u5', 'prenom': 'Admin', 'nom': 'CampusSave', 'email': 'admin@demo.tn', 'role': 'admin', 'actif': true, 'dateInscription': _ilYa(const Duration(days: 20))},
  ];

  final List<Json> _offres = [
    {'id': 'o1', 'titre': 'Capucin + croissant', 'description': 'La pause entre deux cours.', 'categorie': 'BOISSONS', 'prixInitial': 3500, 'prixReduit': 1500, 'quantiteDisponible': 6, 'statut': 'ACTIVE', 'regimes': <String>['VEGETARIEN'], 'recurrente': true, 'photoUrl': '/photos/capucin-croissant.jpg'},
    {'id': 'o2', 'titre': 'Chapati thon-fromage', 'description': 'Préparé à midi.', 'categorie': 'PLATS', 'prixInitial': 4500, 'prixReduit': 2000, 'quantiteDisponible': 0, 'statut': 'EPUISEE', 'regimes': <String>[], 'recurrente': false, 'photoUrl': '/photos/chapati.jpg'},
  ];

  final List<Json> _commerces = [
    {'id': 's10', 'nom': 'Chez Salma', 'type': 'RESTAURANT', 'adresse': 'Rue de la Liberté, Tunis', 'statutValidation': 'EN_ATTENTE'},
    {'id': 's11', 'nom': 'Pâtisserie Amel', 'type': 'PATISSERIE', 'adresse': 'Avenue Habib Bourguiba, Tunis', 'statutValidation': 'EN_ATTENTE'},
    {'id': 's1', 'nom': 'Boulangerie Dar El Khobz', 'type': 'BOULANGERIE', 'adresse': 'Montfleury, Tunis', 'statutValidation': 'VALIDE'},
  ];

  @override
  Future<Json> validerRetrait(String code) async {
    final c = _commandes.where((x) => x['code'] == code.trim().toUpperCase()).firstOrNull;
    if (c == null) _erreur('QR_INVALIDE', 'Code inconnu : vérifiez le code affiché sous le QR code.');
    if (c['statut'] == 'RECUPEREE') _erreur('QR_DEJA_UTILISE', 'Ce code a déjà été utilisé.');
    if (c['statut'] != 'PAYEE' && c['statut'] != 'PRETE') _erreur('QR_INVALIDE', "Cette commande n'est pas payée.");
    c['statut'] = 'RECUPEREE';
    return _attendre(Map<String, dynamic>.from(c));
  }

  @override
  Future<List<Json>> commandes() => _attendre(_commandes.map((c) => Map<String, dynamic>.from(c)).toList());

  @override
  Future<void> marquerPrete(String id) async {
    final c = _commandes.firstWhere((x) => x['id'] == id);
    if (c['statut'] == 'PAYEE') c['statut'] = 'PRETE';
    await _attendre(null);
  }

  @override
  Future<List<Json>> mesOffres() => _attendre(_offres.map((o) => {...o, 'heureDebutRecuperation': _iso(const Duration(hours: 1)), 'heureFinRecuperation': _iso(const Duration(hours: 3))}).toList());

  @override
  Future<void> creerOffre(Json data) async {
    _offres.insert(0, {'id': 'o${++_seq}', 'statut': 'ACTIVE', ...data});
    await _attendre(null);
  }

  @override
  Future<void> modifierOffre(String id, Json data) async {
    final o = _offres.firstWhere((x) => x['id'] == id);
    o.addAll(data);
    await _attendre(null);
  }

  @override
  Future<void> retirerOffre(String id) async {
    _offres.firstWhere((x) => x['id'] == id)['statut'] = 'RETIREE';
    await _attendre(null);
  }

  @override
  Future<Json> statsCommercant() => _attendre({
        'offresActives': _offres.where((o) => o['statut'] == 'ACTIVE').length,
        'commandesDuJour': _commandes.where((c) => c['statut'] != 'ANNULEE').length,
        'chiffreAffaires': _commandes.fold<int>(0, (s, c) => s + (c['montantTotal'] as int)),
        'repasSauves': 14,
        'kgSauves': 5.6,
      });

  @override
  Future<List<Json>> commerces(String statut) =>
      _attendre(_commerces.where((c) => statut.isEmpty || c['statutValidation'] == statut).map((c) => Map<String, dynamic>.from(c)).toList());

  @override
  Future<void> decider(String id, String decision) async {
    _commerces.firstWhere((c) => c['id'] == id)['statutValidation'] = decision;
    await _attendre(null);
  }

  @override
  Future<Json> statsAdmin() => _attendre({
        'utilisateurs': 38,
        'commercesValides': _commerces.where((c) => c['statutValidation'] == 'VALIDE').length,
        'commercesEnAttente': _commerces.where((c) => c['statutValidation'] == 'EN_ATTENTE').length,
        'commandes': 52,
        'paiements': 52,
        'volume': 312500,
        'repasSauves': 74,
      });

  @override
  Future<Json?> monCommerce() => _attendre(Map<String, dynamic>.from(_commerce));

  @override
  Future<List<Json>> utilisateurs({String role = ''}) =>
      _attendre(_utilisateurs.where((u) => role.isEmpty || u['role'] == role).map((u) => Map<String, dynamic>.from(u)).toList());

  @override
  Future<Json> changerActif(String id, bool actif) async {
    final u = _utilisateurs.firstWhere((x) => x['id'] == id);
    if (u['role'] == 'admin') _erreur('ACCES_REFUSE', 'Un compte administrateur ne peut pas être suspendu.');
    u['actif'] = actif;
    return _attendre(Map<String, dynamic>.from(u));
  }
}