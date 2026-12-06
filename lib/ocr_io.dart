import 'dart:io';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'ocr_prepa.dart';

bool get ocrDisponible => Platform.isAndroid || Platform.isWindows;
bool get camera => Platform.isAndroid;

/// Lit le texte d'une photo, hors ligne : ML Kit sur Android, Tesseract embarqué sur Windows.
Future<String> lireImage(String chemin) async {
  if (Platform.isAndroid) {
    final rec = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final prepare = await preparerTicket(chemin);
      final r = await rec.processImage(InputImage.fromFilePath(prepare));
      // on reconstitue les lignes du ticket à partir de la position de chaque morceau de texte
      final morceaux = [
        for (final b in r.blocks)
          for (final l in b.lines) (texte: l.text, x: l.boundingBox.left, yCentre: l.boundingBox.center.dy, hauteur: l.boundingBox.height),
      ];
      final assemble = assemblerLignes(morceaux);
      return assemble.trim().isEmpty ? r.text : assemble;
    } finally {
      await rec.close();
    }
  }
  if (Platform.isWindows) return _tesseract(chemin);
  throw UnsupportedError('OCR non pris en charge ici.');
}

Future<String> _tesseract(String chemin) async {
  final dossier = File(Platform.resolvedExecutable).parent.path;
  final embarque = '$dossier\\tesseract\\tesseract.exe';
  final exe = File(embarque).existsSync() ? embarque : 'tesseract';
  final env = <String, String>{};
  if (File(embarque).existsSync()) env['TESSDATA_PREFIX'] = '$dossier\\tesseract\\tessdata';
  try {
    final prepare = await preparerTicket(chemin);
    // deux lectures (lignes de texte, puis colonne unique) : on garde celle qui contient le plus de prix
    var meilleur = '';
    var meilleurScore = -1;
    for (final psm in ['6', '4']) {
      final r = await Process.run(exe, [prepare, 'stdout', '-l', 'fra', '--oem', '1', '--psm', psm, '--dpi', '300'], environment: env, stdoutEncoding: const SystemEncoding());
      if (r.exitCode != 0) {
        if (meilleurScore < 0 && psm == '4') throw StateError('${r.stderr}');
        continue;
      }
      final texte = r.stdout as String;
      final score = RegExp(r'\d+[.,]\d{2}').allMatches(texte).length;
      if (score > meilleurScore) {
        meilleurScore = score;
        meilleur = texte;
      }
    }
    return meilleur;
  } on ProcessException {
    throw StateError('Tesseract est introuvable. Placez-le dans le dossier « tesseract » à côté de Panieco.exe.');
  }
}

/// Scanner de document Android (outil Google, hors ligne) : recadre, redresse et éclaircit le ticket.
/// Renvoie le chemin de l'image nettoyée, ou null si l'utilisateur annule.
Future<String?> scannerTicket({bool galerie = false}) async {
  final s = DocumentScanner(options: DocumentScannerOptions(documentFormats: {DocumentFormat.jpeg}, pageLimit: 1, mode: ScannerMode.full, isGalleryImport: galerie));
  try {
    final r = await s.scanDocument();
    final img = r.images;
    return (img == null || img.isEmpty) ? null : img.first;
  } finally {
    await s.close();
  }
}
