import 'dart:async';
import 'package:flutter/foundation.dart';
import 'alertes.dart';
import 'demarrage.dart';
import 'geo.dart';
import 'offres_page.dart' show SourceOffres;
import 'sources/sources.dart';
import 'store.dart';
import 'synchro.dart';

enum EtatSource { attente, enCours, ok, echec }

/// Une ligne de la carte « Mise à jour » : une source, son état, ce qu'elle a trouvé et quand.
class LigneMaj {
  final String nom;
  EtatSource etat = EtatSource.attente;
  int? nombre;
  DateTime? heure;
  String detail = '';
  LigneMaj(this.nom);
}

class _Tache {
  final String nom;
  final Future<int> Function() travail;
  final String libelleNombre; // « offres », « prix », « magasins »
  _Tache(this.nom, this.travail, this.libelleNombre);
}

/// Mise à jour UNIQUE des promos, des prix et des magasins proches : l'ouverture, les boutons, le changement d'adresse,
/// de pays, de rayon ou d'enseignes passent tous par ici, donc un seul état à afficher et une seule notification.
class MajService extends ChangeNotifier {
  static final Expando<MajService> _instances = Expando();
  static MajService pour(Store s) => _instances[s] ??= MajService(s)..surveiller();

  final Store s;
  final SyncEtat sync = SyncEtat();
  /// Réglables pour les tests.
  List<SourceOffres> Function(Store) sources = sourcesPour;
  Future<int> Function(Store)? magasins;
  Future<bool> Function() enLigne = Demarrage.enLigne;
  Future<String?> Function(Store) alertes = (s) => notifierBaisses(s, seulementDansApp: true);
  Duration delaiRelance = const Duration(milliseconds: 500);
  Duration limiteSource = const Duration(seconds: 120);

  MajService(this.s);

  List<LigneMaj> lignes = [];
  bool enCours = false;
  String raison = '';
  DateTime? derniereComplete;
  bool horsLigne = false;
  /// Texte de la dernière notification de baisse de prix, à afficher une fois dans l'application.
  final ValueNotifier<String?> baisses = ValueNotifier(null);

  Future<void>? _courant;
  bool _encore = false;
  Timer? _delai;
  Timer? _reessai;
  int _essaisMagasins = 0;
  /// Attentes avant un nouvel essai de « Magasins proches » après un échec (serveurs de cartes surchargés).
  List<Duration> delaisEssais = const [Duration(minutes: 2), Duration(minutes: 5)];
  bool _avecMagasins = false; // la liste des magasins proches n'est relue que si le lieu ou le rayon a changé (ou si elle est vide)
  String _signature = '';

  /// Se relance toute seule quand le lieu, le pays, le rayon ou les enseignes changent (y compris une modification de l'adresse).
  void surveiller() {
    _signature = _calculerSignature();
    s.addListener(_surChangement);
  }

  String _calculerSignature() => [
        s.pays,
        s.adresse.trim(),
        s.depart?.lat.toStringAsFixed(3),
        s.depart?.lon.toStringAsFixed(3),
        s.rayonKm,
        (s.enseignes.toList()..sort()).join(','),
        s.domicileActif,
      ].join('|');

  void _surChangement() {
    final n = _calculerSignature();
    if (n == _signature) return;
    _signature = n;
    _avecMagasins = true;
    demanderRelance('Lieu ou réglages modifiés');
  }

  /// Adresse (re)validée par l'utilisateur : relit les magasins et les offres même si rien n'a changé dans les réglages.
  void relancerLieu() {
    _avecMagasins = true;
    demanderRelance('Adresse vérifiée');
  }

  /// Relance après une courte attente : plusieurs modifications rapprochées (adresse puis position, par exemple) ne font qu'une mise à jour.
  void demanderRelance(String pourquoi) {
    _delai?.cancel();
    _reessai?.cancel();
    _delai = Timer(delaiRelance, () => lancer(raison: pourquoi, relance: true));
  }

  List<_Tache> _taches(List<SourceOffres>? voulues, List<Source> extra) => [
        for (final src in voulues ?? sources(s)) _Tache(src.nom, () => src.actualiser(s), 'offres'),
        if (voulues == null && s.depart != null && (_avecMagasins || s.magasinsProches.isEmpty || s.magasinsAnciens))
          _Tache('Magasins proches', () async {
            if (magasins != null) return magasins!(s);
            try {
              final m = await magasinsAutour(s.depart!, rayonKm: s.rayonKm);
              await s.enregistrerMagasins(m);
              return m.length;
            } catch (_) {
              // serveurs de cartes en panne : la dernière liste valide est gardée et reste utilisée (pas d'erreur tant qu'on a une liste)
              if (s.magasinsProches.isNotEmpty) return s.magasinsProches.length;
              rethrow;
            }
          }, 'magasins'),
        for (final e in extra) _Tache(e.nom, () async {
          await e.maj();
          return 0;
        }, ''),
      ];

  /// Lance la mise à jour. Si une mise à jour tourne déjà, elle sera refaite juste après (avec les réglages les plus récents) au lieu
  /// d'en démarrer une deuxième. [attendreMax] : rend la main plus tôt (ouverture de l'application) sans arrêter le travail.
  Future<void> lancer({String raison = 'Mise à jour', List<SourceOffres>? sources, List<Source> extra = const [], Duration? attendreMax, bool relance = false}) {
    if (_courant != null) {
      // une demande ordinaire se joint au travail en cours ; seul un changement de réglages (relance) en déclenche un nouveau, avec les valeurs à jour
      if (relance) _encore = true;
      return attendreMax == null ? _courant! : _courant!.timeout(attendreMax, onTimeout: () {});
    }
    final f = _boucle(raison, sources, extra);
    _courant = f.whenComplete(() => _courant = null);
    return attendreMax == null ? _courant! : _courant!.timeout(attendreMax, onTimeout: () {});
  }

  Future<void> _boucle(String raison, List<SourceOffres>? sources, List<Source> extra) async {
    do {
      _encore = false;
      await _executer(raison, sources, extra);
    } while (_encore);
  }

  /// « 41 offres », « 1 offre », ou une phrase claire quand il n'y a rien de nouveau (Open Prices ne compte que les prix nouveaux).
  static String _detail(int n, String lib) {
    if (n == 0) {
      return switch (lib) {
        'prix' => 'À jour, aucun nouveau prix',
        'offres' => 'À jour, aucune offre cette semaine',
        'magasins' => 'Aucun magasin trouvé',
        _ => 'À jour',
      };
    }
    if (n == 1) return '1 ${lib.endsWith('s') ? lib.substring(0, lib.length - 1) : lib}';
    return '$n $lib';
  }

  Future<void> _executer(String pourquoi, List<SourceOffres>? voulues, List<Source> extra) async {
    final taches = _taches(voulues, extra);
    // les nouveaux essais automatiques des magasins sont silencieux : pas de logo qui tourne, l'état reste visible dans la carte des Offres
    final silencieux = pourquoi == 'Nouvel essai des magasins';
    _avecMagasins = false;
    raison = pourquoi;
    enCours = true;
    horsLigne = false;
    lignes = [for (final t in taches) LigneMaj(t.nom)];
    if (!silencieux) {
      sync.etats.clear();
      sync.debut('Mise à jour…');
    }
    notifyListeners();
    if (taches.isEmpty) {
      enCours = false;
      if (!silencieux) sync.fin('Rien à mettre à jour.');
      notifyListeners();
      return;
    }
    if (!await enLigne()) {
      horsLigne = true;
      for (final l in lignes) {
        l.etat = EtatSource.echec;
        l.detail = 'Hors ligne';
      }
      enCours = false;
      if (!silencieux) sync.fin('Hors ligne : mise à jour reprise avec Internet.');
      notifyListeners();
      return;
    }
    var faits = 0;
    void progres() {
      if (!silencieux) sync.message = faits >= taches.length ? 'Mise à jour…' : 'Mise à jour · $faits sur ${taches.length}';
      notifyListeners();
    }

    await Future.wait([
      for (var i = 0; i < taches.length; i++)
        () async {
          final l = lignes[i], t = taches[i];
          l.etat = EtatSource.enCours;
          if (!silencieux) sync.signaler(t.nom, 'cours');
          progres();
          try {
            final n = await t.travail().timeout(limiteSource);
            l.etat = EtatSource.ok;
            l.nombre = t.libelleNombre.isEmpty ? null : n;
            l.detail = t.libelleNombre.isEmpty ? 'À jour' : _detail(n, t.nom == 'Open Prices' ? 'prix' : t.libelleNombre);
            if (!silencieux) sync.etats[t.nom] = 'ok';
          } on TimeoutException {
            l.etat = EtatSource.echec;
            l.detail = 'Trop lent : réessayez plus tard';
            if (!silencieux) sync.etats[t.nom] = 'echec';
          } catch (e) {
            l.etat = EtatSource.echec;
            l.detail = messageErreur(e);
            if (!silencieux) sync.etats[t.nom] = 'echec';
          }
          l.heure = DateTime.now();
          faits++;
          progres();
        }(),
    ]);
    final echec = lignes.any((l) => l.etat == EtatSource.echec);
    final essaisAvant = _essaisMagasins;
    // serveurs de cartes surchargés : on réessaie seul, 2 min puis 5 min plus tard, tant que l'application est ouverte
    final magasinsKo = lignes.any((l) => l.nom == 'Magasins proches' && l.etat == EtatSource.echec);
    _reessai?.cancel();
    if (!magasinsKo) {
      _essaisMagasins = 0;
    } else if (_essaisMagasins < delaisEssais.length) {
      _reessai = Timer(delaisEssais[_essaisMagasins++], () {
        _avecMagasins = true;
        lancer(raison: 'Nouvel essai des magasins', relance: true);
      });
    }
    await s.marquerMaj();
    if (!echec) derniereComplete = DateTime.now();
    enCours = false;
    // UNE seule notification, une fois les prix à jour (jamais pendant le travail)
    final texte = await alertes(s);
    if (texte != null) baisses.value = texte;
    // seuls les magasins proches ont échoué, et ce n'est pas la première fois : on n'affiche plus rien à côté du logo (la carte des Offres montre l'état)
    final seulementMagasins = echec && lignes.where((l) => l.etat == EtatSource.echec).every((l) => l.nom == 'Magasins proches');
    if (!silencieux) sync.fin(echec ? (seulementMagasins && essaisAvant >= 1 ? '' : 'Mise à jour incomplète.') : 'Tout est à jour.');
    notifyListeners();
  }

  @override
  void dispose() {
    _delai?.cancel();
    _reessai?.cancel();
    s.removeListener(_surChangement);
    super.dispose();
  }
}
