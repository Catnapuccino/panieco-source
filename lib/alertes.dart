import 'natif.dart';
import 'plan_page.dart' show eur;
import 'store.dart';

/// Cherche les baisses de prix (produits de la Liste, favoris et produits suivis seulement), envoie UNE notification Android (sauf application ouverte)
/// et retourne le texte à afficher dans l'application, ou null s'il n'y a rien de nouveau.
Future<String?> notifierBaisses(Store s, {Future<bool> Function(String, String)? notifier, bool seulementDansApp = false}) async {
  final b = s.nouvellesBaisses();
  if (b.isEmpty) return null;
  final texte = b.take(3).map((x) => '${x.$1} : ${eur(x.$3)} → ${eur(x.$4)} chez ${x.$2}').join('\n');
  final plus = b.length > 3 ? '\n+ ${b.length - 3} autre(s)' : '';
  // application ouverte : bandeau dans l'application seulement (pas de doublon avec le menu de notifications)
  if (!seulementDansApp) await (notifier ?? Natif.notifier)(b.length == 1 ? 'Baisse de prix' : '${b.length} baisses de prix', texte + plus);
  return '$texte$plus';
}
