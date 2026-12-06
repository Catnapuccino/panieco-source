import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'carte_feuille.dart';
import 'geo.dart';
import 'icones.dart';
import 'plan.dart';
import 'plan_page.dart' show eur;
import 'store.dart';

const _orange = PdfColor.fromInt(0xFFF4A640);
const _creme = PdfColor.fromInt(0xFFFFF1DC);

Future<pw.ThemeData> _theme() async => pw.ThemeData.withFont(
      base: pw.Font.ttf(await rootBundle.load('assets/polices/Roboto-Regular.ttf')),
      bold: pw.Font.ttf(await rootBundle.load('assets/polices/Roboto-Bold.ttf')),
    );

/// Petite image d'un émoji (les polices de PDF n'ont pas les émojis : on utilise des images fournies avec l'app).
Future<pw.ImageProvider?> _icone(String emoji, Map<String, pw.ImageProvider?> cache) async {
  if (cache.containsKey(emoji)) return cache[emoji];
  final hex = emoji.runes.map((r) => r.toRadixString(16)).join('-');
  try {
    return cache[emoji] = pw.MemoryImage((await rootBundle.load('assets/icones/$hex.png')).buffer.asUint8List());
  } catch (_) {
    return cache[emoji] = null;
  }
}

String _qte(Article? a) => a == null || (a.quantite == 1 && a.unite == 'pièce') ? '' : '${a.quantite.toString().replaceAll(RegExp(r'\.0$'), '')} ${a.unite}';

pw.Widget _ligne(pw.ImageProvider? icone, String nom, String qte, {double? prix}) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: .6))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.Container(width: 20, height: 20, decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey800, width: 1.8), borderRadius: pw.BorderRadius.circular(3))),
        pw.SizedBox(width: 12),
        if (icone != null) pw.Image(icone, width: 20, height: 20) else pw.SizedBox(width: 20),
        pw.SizedBox(width: 10),
        pw.Expanded(child: pw.RichText(text: pw.TextSpan(style: const pw.TextStyle(fontSize: 14), children: [pw.TextSpan(text: nom), if (qte.isNotEmpty) pw.TextSpan(text: '   $qte', style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey600))]))),
        if (prix != null) pw.Text(eur(prix), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      ]),
    );

pw.Widget _titreBloc(String t, {String? droite}) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 14, bottom: 2),
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: pw.BoxDecoration(color: _creme, borderRadius: pw.BorderRadius.circular(5)),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(t.toUpperCase(), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        if (droite != null) pw.Text(droite, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      ]),
    );

pw.Widget _entete(String titre, String sous, String? logoSvg) => pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _orange, width: 2.5))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (logoSvg != null) pw.Padding(padding: const pw.EdgeInsets.only(right: 10), child: pw.SvgImage(svg: logoSvg, width: 46, height: 46)),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('Panieco', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFFE48A2A))),
          pw.Text(titre, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        ]),
        pw.Spacer(),
        pw.Text(sous, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
      ]),
    );

Future<String?> _logo() async {
  try {
    return await rootBundle.loadString('assets/logo.svg');
  } catch (_) {
    return null;
  }
}

String _date() {
  final d = DateTime.now();
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Liste de courses par rayon : cases à cocher, petite icône, quantité.
Future<Uint8List> feuilleListe(Store s) async {
  final doc = pw.Document(theme: await _theme());
  final cache = <String, pw.ImageProvider?>{};
  final logo = await _logo();
  final cochees = s.articles.where((a) => a.coche).toList();
  final blocs = <pw.Widget>[];
  for (final r in s.rayons) {
    final mes = cochees.where((a) => a.rayon == r).toList();
    if (mes.isEmpty) continue;
    blocs.add(_titreBloc(r));
    for (final a in mes) {
      blocs.add(_ligne(await _icone(iconeArticle(s, a), cache), a.nom, _qte(a)));
    }
  }
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
    footer: (_) => pw.Text('Panieco', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500)),
    build: (_) => [_entete('Liste de courses', '${_date()} · ${cochees.length} article${cochees.length > 1 ? 's' : ''}', logo), ...blocs],
  ));
  return doc.save();
}

/// Carte du trajet : vraie carte (tuiles OpenStreetMap) en fond si le réseau répond, sinon schéma simple.
pw.Widget? _carteTrajet(Store s, ResultatPlan r, {FondCarte? fond, List<Point> trace = const []}) {
  final dep = s.depart;
  if (dep == null || !s.trajetActif) return null;
  final noms = [for (final m in r.ordre) if (s.positionMagasin(m) != null) m];
  if (noms.isEmpty) return null;
  final pts = <(String, Point)>[('Domicile', dep), for (final m in noms) (m, s.positionMagasin(m)!)];
  const w = 500.0, h = 200.0;
  List<(double, double)> route, trajetPts;
  if (fond != null) {
    final k = w / fond.largeur;
    (double, double) xy(Point p) {
      final q = fond.xy(p);
      return (q.$1 * k, q.$2 * k);
    }
    route = [for (final p in pts) xy(p.$2)];
    trajetPts = trace.length >= 2 ? [for (final p in trace) xy(p)] : [...route, route.first];
  } else {
    final minLat = pts.map((p) => p.$2.lat).reduce((a, b) => a < b ? a : b), maxLat = pts.map((p) => p.$2.lat).reduce((a, b) => a > b ? a : b);
    final minLon = pts.map((p) => p.$2.lon).reduce((a, b) => a < b ? a : b), maxLon = pts.map((p) => p.$2.lon).reduce((a, b) => a > b ? a : b);
    const marge = 30.0, margeX = 70.0;
    final dLat = (maxLat - minLat).abs() < 1e-6 ? 1e-3 : maxLat - minLat;
    final dLon = (maxLon - minLon).abs() < 1e-6 ? 1e-3 : maxLon - minLon;
    (double, double) xy(Point p) => (margeX + (p.lon - minLon) / dLon * (w - 2 * margeX), h - marge - (p.lat - minLat) / dLat * (h - 2 * marge));
    route = [for (final p in pts) xy(p.$2)];
    trajetPts = [...route, route.first];
  }
  return pw.Container(
    width: w,
    height: h,
    decoration: pw.BoxDecoration(color: PdfColors.grey100, border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(6)),
    child: pw.Stack(children: [
      if (fond != null) pw.Positioned.fill(child: pw.Image(pw.MemoryImage(fond.png), fit: pw.BoxFit.cover)),
      pw.Positioned.fill(
        child: pw.CustomPaint(
          painter: (canvas, size) {
            canvas
              ..setStrokeColor(fond != null ? PdfColor.fromInt(0xFFD2691E) : _orange)
              ..setLineWidth(fond != null ? 3.5 : 2.5);
            canvas.moveTo(trajetPts.first.$1, h - trajetPts.first.$2);
            for (final p in trajetPts.skip(1)) {
              canvas.lineTo(p.$1, h - p.$2);
            }
            canvas.strokePath();
          },
        ),
      ),
      for (var i = 0; i < pts.length; i++) ...[
        pw.Positioned(left: route[i].$1 - 6, top: route[i].$2 - 6, child: pw.Container(width: 12, height: 12, decoration: pw.BoxDecoration(color: i == 0 ? PdfColors.grey800 : _orange, shape: pw.BoxShape.circle, border: pw.Border.all(color: PdfColors.white, width: 1.5)))),
        pw.Positioned(
          left: route[i].$1 + 9,
          top: route[i].$2 - 8,
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(3)),
            child: pw.Text(i == 0 ? 'Domicile' : '$i. ${pts[i].$1}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
          ),
        ),
      ],
    ]),
  );
}

/// Feuille de courses du plan : magasin par magasin, grosses cases, icône, quantité et prix en €.
Future<Uint8List> feuillePlan(Store s) async {
  final r = calculerPlan(s);
  final logo = await _logo();
  final doc = pw.Document(theme: await _theme());
  final cache = <String, pw.ImageProvider?>{};
  final art = {for (final a in s.articles) a.nom: a};
  final blocs = <pw.Widget>[];
  final noms = (r.ordre.isEmpty ? r.parMagasin.keys.toList() : r.ordre).where(r.parMagasin.containsKey);
  for (final m in noms) {
    final lignes = r.parMagasin[m]!;
    blocs.add(_titreBloc(m, droite: 'Total ${eur(lignes.fold(0.0, (t, l) => t + l.prix))}'));
    for (final l in lignes) {
      final a = art[l.produit];
      blocs.add(_ligne(await _icone(a == null ? '🛒' : iconeArticle(s, a), cache), l.produit, _qte(a), prix: l.prix));
    }
  }
  // rubrique « Autre » : produits sans prix connu, à cocher quand même
  if (r.aCompleter.isNotEmpty) {
    blocs.add(_titreBloc('Autre · à compléter'));
    for (final nom in r.aCompleter) {
      final a = art[nom];
      blocs.add(_ligne(await _icone(a == null ? '🛒' : iconeArticle(s, a), cache), nom, _qte(a)));
    }
  }
  // carte : fond OpenStreetMap + vrai tracé si le réseau répond (quelques secondes au plus), sinon schéma simple
  FondCarte? fond;
  var trace = <Point>[];
  double km = r.km;
  final dep = s.depart;
  final connus = [for (final m in r.ordre) if (s.positionMagasin(m) != null) s.positionMagasin(m)!];
  final modeReel = s.modeTrajet == 'Mixte' ? (voitureUtilisee(s, r.ordre) ? 'Voiture' : 'À pied') : s.modeTrajet;
  if (dep != null && s.trajetActif && connus.isNotEmpty) {
    try {
      final t = await trajetEntre([dep, ...connus, dep], mode: modeReel).timeout(const Duration(seconds: 10));
      if (!t.estime) {
        trace = t.trace;
        km = t.km;
      }
    } catch (_) {}
    try {
      fond = await fondDeCarte([dep, ...connus, ...trace]).timeout(const Duration(seconds: 20));
    } catch (_) {}
  }
  final carburant = r.carburant == 0 ? 0.0 : (km == r.km ? r.carburant : coutCarburant(km, prixLitre: s.prixLitre, conso: s.conso));
  final nb = r.parMagasin.values.fold<int>(0, (t, l) => t + l.length) + r.aCompleter.length;
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
    footer: (_) => pw.Text('Panieco', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500)),
    build: (_) => [
      _entete('Liste de courses', '${_date()} · $nb article${nb > 1 ? 's' : ''}', logo),
      ...blocs,
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18),
        child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Total ${eur(r.total)}${r.economie > 0 ? '   économie ${eur(r.economie)}' : ''}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
      ),
      if (_carteTrajet(s, r, fond: fond, trace: trace) != null) ...[
        pw.SizedBox(height: 16),
        pw.Text('Trajet : du domicile vers les magasins, du plus proche au plus loin', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        _carteTrajet(s, r, fond: fond, trace: trace)!,
        pw.SizedBox(height: 6),
        pw.Text('${km.toStringAsFixed(1)} km aller-retour · environ ${(km / (modeReel == 'À pied' ? 5 : 35) * 60).round()} min · carburant ${eur(carburant)} · total avec trajet ${eur(r.total + carburant)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.Text(fond != null ? 'Fond de carte © OpenStreetMap contributeurs.' : 'Carte schématique (positions des magasins repérés autour de votre domicile ; fond de carte indisponible hors ligne).', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      ],
    ],
  ));
  return doc.save();
}

Future<void> imprimerListe(Store s) async => Printing.layoutPdf(onLayout: (_) => feuilleListe(s), name: 'liste-de-courses');
Future<void> imprimerPlan(Store s) async => Printing.layoutPdf(onLayout: (_) => feuillePlan(s), name: 'feuille-de-courses');
