/// Version sans OCR (aperçus web de test).
Future<String> lireImage(String chemin) async => throw UnsupportedError('OCR indisponible sur cette plateforme.');
bool get ocrDisponible => false;
bool get camera => false;
Future<String?> scannerTicket({bool galerie = false}) async => null;
