// Scanner du QR code de retrait (caméra du téléphone, ou webcam dans Chrome).
// Le QR code de l'étudiant contient le code de sa commande (CS-…) : l'écran le lit
// puis le renvoie à l'onglet « Retrait », qui le valide comme un code saisi à la main.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';

class EcranScanner extends StatefulWidget {
  const EcranScanner({super.key});

  // Ouvre le scanner ; renvoie le code lu, ou null si le commerçant annule
  static Future<String?> ouvrir(BuildContext context) =>
      Navigator.push<String>(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const EcranScanner()));

  @override
  State<EcranScanner> createState() => _EcranScannerState();
}

class _EcranScannerState extends State<EcranScanner> {
  final _controleur = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _lu = false; // un seul code par ouverture
  bool _lampe = false;
  String _indice = '';

  // Un code de commande CampusSave : « CS- » suivi de lettres et de chiffres
  static final _codeCommande = RegExp(r'^CS-?[A-Z0-9]{3,10}$');

  void _detecte(BarcodeCapture capture) {
    if (_lu) return;
    for (final b in capture.barcodes) {
      final valeur = b.rawValue?.trim().toUpperCase() ?? '';
      if (_codeCommande.hasMatch(valeur)) {
        _lu = true;
        HapticFeedback.mediumImpact();
        Navigator.pop(context, valeur);
        return;
      }
    }
    // Un QR code qui n'est pas celui d'une commande (lien, autre application…)
    if (mounted) setState(() => _indice = "Ce QR code n'est pas celui d'une commande CampusSave.");
  }

  Future<void> _basculerLampe() async {
    try {
      await _controleur.toggleTorch();
      if (mounted) setState(() => _lampe = !_lampe);
    } catch (_) {
      if (mounted) setState(() => _indice = "Pas de lampe disponible sur cet appareil.");
    }
  }

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final taille = MediaQuery.of(context).size.shortestSide * 0.68;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scanner le QR code'),
        actions: [
          IconButton(
            tooltip: _lampe ? 'Éteindre la lampe' : 'Allumer la lampe',
            icon: Icon(_lampe ? Icons.flash_on : Icons.flash_off),
            onPressed: _basculerLampe,
          ),
        ],
      ),
      body: Stack(fit: StackFit.expand, children: [
        MobileScanner(controller: _controleur, onDetect: _detecte),
        // Cadre de visée
        Center(
          child: Container(
            width: taille,
            height: taille,
            decoration: BoxDecoration(
              border: Border.all(color: C.creme, width: 3),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 32,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: const Color(0xA6000000), borderRadius: BorderRadius.circular(16)),
              child: Text(
                _indice.isEmpty ? "Placez le QR code de l'étudiant dans le cadre." : _indice,
                textAlign: TextAlign.center,
                style: TextStyle(color: _indice.isEmpty ? Colors.white : C.blePale, fontSize: 15),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('Saisir le code à la main'),
            ),
          ]),
        ),
      ]),
    );
  }
}