import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'ocr.dart' show camera;
import 'theme.dart';

/// Lit un code-barres avec la caméra (Android) ; sur PC, saisie à la main.
/// Retourne le code lu, ou null.
Future<String?> scannerCode(BuildContext context, {String titre = 'Scanner un code-barres', bool soloProduit = false}) async {
  if (camera) {
    return Navigator.push<String>(context, MaterialPageRoute(builder: (_) => _ScanPage(titre: titre, soloProduit: soloProduit)));
  }
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: C.card,
      title: Text(titre),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(soloProduit ? 'Sur PC, tapez le numéro sous le code-barres du produit (sur l’emballage, pas celui du ticket).' : 'Sur PC, tapez le numéro sous le code-barres.', style: TextStyle(color: C.muted, fontSize: T.petit)),
        TextField(key: const Key('code-manuel'), controller: c, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Numéro')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: C.orange, foregroundColor: C.ink), onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}

class _ScanPage extends StatefulWidget {
  final String titre;
  final bool soloProduit;
  const _ScanPage({required this.titre, required this.soloProduit});
  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  // codes-barres de produits (EAN/UPC) seulement : celui du bas d'un ticket (Code 128…) n'est pas un produit
  late final MobileScannerController _c = MobileScannerController(
    formats: widget.soloProduit ? const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE] : const [BarcodeFormat.all],
    detectionSpeed: DetectionSpeed.noDuplicates,
    cameraResolution: const Size(640, 480), // aperçu léger : moins d'images à afficher, lecture des codes toujours nette
  );
  String? _astuce;
  bool _fini = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.titre), backgroundColor: C.bg, actions: [IconButton(onPressed: _c.toggleTorch, icon: Icon(Icons.flashlight_on_rounded, color: C.orange))]),
        body: Stack(children: [
          MobileScanner(
            controller: _c,
            // plus d'écran noir muet : on explique (autorisation caméra refusée, caméra occupée…)
            errorBuilder: (context, e) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(e.errorCode == MobileScannerErrorCode.permissionDenied ? 'La caméra n’est pas autorisée. Autorisez-la dans les réglages d’Android pour Panieco, puis réessayez.' : 'La caméra ne démarre pas (${e.errorCode.name}). Fermez les autres applications qui l’utilisent, puis réessayez.', textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
              ),
            ),
            onDetect: (cap) {
              if (_fini || cap.barcodes.isEmpty) return;
              final v = cap.barcodes.first.rawValue;
              if (v == null) return;
              _fini = true;
              Navigator.pop(context, v);
            },
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
              child: Text(_astuce ?? (widget.soloProduit ? 'Visez le code-barres du produit, sur son emballage (lignes verticales avec un numéro de 8 ou 13 chiffres). Pas celui du ticket de caisse.' : 'Visez le code-barres de la carte.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: T.texte)),
            ),
          ),
        ]),
      );
}
