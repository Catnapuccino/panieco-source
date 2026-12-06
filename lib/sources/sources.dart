import '../offres_page.dart' show SourceOffres;
import '../store.dart';
import 'aldi.dart';
import 'lidl.dart';
import 'offre.dart';
import 'open_prices.dart';
import 'reseau.dart';

Prix _enPrix(Store s, String magasin, Offre o) {
  final c = s.catalogue?.trouver(o.libelle);
  return Prix(c != null && c.sur ? c.produit.nom : o.libelle, magasin, o.prix, DateTime.now(), offre: true, fin: o.fin, debut: o.debut, url: o.url);
}

class SourceLidl implements SourceOffres {
  final Telecharger? dl;
  SourceLidl({this.dl});
  @override
  String get nom => 'Lidl';
  @override
  Future<int> actualiser(Store s) async {
    final offres = s.pays == 'Belgique' ? await offresLidlBE(dl: dl) : await offresLidl(dl: dl);
    await s.remplacerOffres(nom, [for (final o in offres) _enPrix(s, nom, o)]);
    return offres.length;
  }
}

class SourceAldi implements SourceOffres {
  final Telecharger? dl;
  SourceAldi({this.dl});
  @override
  String get nom => 'Aldi';
  @override
  Future<int> actualiser(Store s) async {
    final offres = await offresAldi(dl: dl, ville: s.ville, belgique: s.pays == 'Belgique');
    await s.remplacerOffres(nom, [for (final o in offres) _enPrix(s, nom, o)]);
    return offres.length;
  }
}

/// Sources automatiques disponibles pour le pays de l'utilisateur.
List<SourceOffres> sourcesPour(Store s) => [
      if (s.enseignes.contains('Lidl')) SourceLidl(),
      if (s.enseignes.contains('Aldi')) SourceAldi(),
      // prix normaux (pas seulement les promos) : Belgique surtout, où il n'y a pas d'autre source automatique
      if (s.depart != null && s.enseignes.isNotEmpty) SourceOpenPrices(),
    ];

String messageErreur(Object e) {
  if (e is Blocage) return 'accès refusé par le site (${e.raison})';
  final t = e.toString();
  // jamais d'erreur SQL brute dans l'écran : le détail reste dans le rapport d'erreur
  if (RegExp(r'DatabaseException|SQLITE|sqflite', caseSensitive: false).hasMatch(t)) return 'enregistrement impossible sur cet appareil (base de données). Réessayez ; si cela continue, utilisez Support.';
  final court = t.replaceFirst(RegExp(r'^(Exception|Bad state|Unsupported operation|FormatException|StateError|HttpException): ?'), '').split('\n').first.trim();
  return court.length > 140 ? '${court.substring(0, 140)}…' : court;
}
