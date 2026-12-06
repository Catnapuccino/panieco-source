import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'theme.dart';

class _Diapo {
  final String titre, texte;
  final List<String> images;
  const _Diapo(this.titre, this.texte, this.images);
}

const _diapos = [
  _Diapo('Votre liste de courses', 'Tapez un produit dans la barre pour l’ajouter. Les rayons se déplient d’un appui. Un produit décoché est une petite tuile ; touchez-la pour l’acheter : elle devient une carte avec la quantité et le prix. L’étoile ☆ met un produit en favori d’un seul appui, et le bouton ↗ ouvre sa fiche avec le lien vers le site du magasin ; touchez la quantité (ou appuyez longuement) pour la changer, choisir l’unité (kg, g, L, mL, pièce…), le rayon ou l’icône. Pour partager la Liste par SMS ou WhatsApp, ou restaurer une sauvegarde, rendez-vous dans le Plan de courses. Dans le menu ⋯ ou dans le Plan, « Listes modèles » crée des listes toutes faites (« semaine type ») à ajouter à la Liste en un geste. Sur Android : micro pour dicter vos produits, et widget de la Liste à ajouter sur l’écran d’accueil.', ['liste', 'modeles', 'quantite']),
  _Diapo('Une fiche pour chaque produit', 'Dans la Liste, tapez le nom d’un produit puis touchez-le : sa fiche montre son rayon, son contenu et son dernier relevé, puis le prix dans chaque magasin, le moins cher en premier, avec un lien vers la page du produit chez le magasin (ou une recherche sur son site). Vous pouvez y modifier le produit (nom, rayon, icône), voir son historique avec un graphique, ou demander une notification quand son prix baisse. Les produits de votre Liste sont déjà suivis.', ['fiche', 'graphe']),
  _Diapo('Les prix', 'Panieco lit aussi Open Prices (base de prix ouverte) autour de votre adresse, pour vos enseignes : utile en Belgique. Scannez un ticket de caisse ou un code-barres (celui du produit, sur l’emballage) pour enregistrer des prix, ou saisissez-les à la main. « Importer une page web » lit une page publique (lien https), vous laisse contrôler chaque ligne, puis enregistre les prix ; les promos arrivent dans Offres avec leurs dates.', ['prix']),
  _Diapo('Corriger un ticket scanné', 'Touchez une ligne du ticket pour la corriger. Dans « Produit de base », tapez quelques lettres pour chercher plus vite. Si le produit n’existe pas, créez-le en choisissant son rayon : il sera retrouvé ensuite partout, même dans la Liste.', ['prod1', 'prod2']),
  _Diapo('Les offres de la semaine', 'La mise à jour est automatique : une fois par jour, et dès que vous changez ou modifiez l’adresse, le pays, le rayon ou vos magasins. La carte en haut de l’onglet montre où elle en est, source par source. Vous pouvez aussi actualiser à la main, tout d’un coup (l’animation du panier s’affiche au plus 15 secondes, puis la carte prend le relais pendant que le logo tourne) ou magasin par magasin. Une seule notification de baisse de prix arrive à la fin, pour votre Liste, vos favoris et vos produits suivis. Seuls les magasins qui ont des offres sont affichés ; les autres sont regroupés sur une ligne « Sans offre cette semaine ». Pour un magasin sans mise à jour automatique (leur politique interdit la récupération de leurs données), utilisez « Importer une page web » dans Prix et produits › Ajouter un produit ou un prix : lien public, contrôle des lignes, puis les promos arrivent ici.', ['offres1', 'offres2']),
  _Diapo('Le plan de courses', 'Panieco répartit vos produits entre les magasins les moins chers. Dès que votre adresse est connue, un parcours en étapes s’affiche en bas de page (« Étape 1 : … », distance et durée selon À pied, Voiture ou Mixte, puis le retour). Cochez au fil de vos achats. En bas : « Mode magasin », puis Tout cocher, Tout décocher, Imprimer, Partager la Liste, Sauvegardes, Listes modèles et Courses terminées ; la section Navigation ouvre Maps ou Waze avec la route réelle.', ['plan', 'plan2']),
  _Diapo('Le mode magasin', 'Un écran simple pour faire vos courses : un magasin par onglet, de gros produits à cocher. Balayez l’image pour voir l’écran.', ['mode1', 'mode2']),
  _Diapo('Imprimer', 'Imprimez votre plan : produits par magasin, cases à cocher et trajet sur la carte. Balayez l’image pour voir la feuille.', ['imp1', 'imp2']),
  _Diapo('Votre magasin préféré', 'Sous chaque magasin du plan, « Choisir mon magasin » liste ceux de l’enseigne détectés autour de chez vous. Choisissez le vôtre : le plan, la carte, Maps et Waze iront toujours là. Sans choix, c’est le plus proche. Le rayon de recherche (3 à 50 km) se règle dans Réglages › Domicile et région, où l’étoile ★ choisit aussi un magasin.', ['fav1', 'fav2', 'fav3']),
  _Diapo('Plusieurs lieux', 'Domicile, vacances… Chaque lieu a son adresse, son rayon et ses magasins préférés. Ajoutez-les dans le plan, ou dans Réglages › Domicile et région.', ['lieux1', 'lieux2']),
  _Diapo('Partager avec votre foyer', 'Dans Réglages › Foyer, un appareil crée le foyer et affiche un QR code : les autres le scannent, c’est tout (Tailscale requis). Quand vous êtes tous connectés, la liste commune se met à jour en direct, sans demande. Si vous avez ajouté des produits hors connexion, Panieco vous demande à la reconnexion s’ils rejoignent la liste commune ; les changements des autres sont appliqués d’office (une option permet de demander aussi avant de les recevoir). Vos réglages, promos et lieux ne sont jamais partagés.', ['foyer1', 'foyer2']),
  _Diapo('Réglages et aide', 'Les Réglages sont rangés par rubriques : Mes courses, Prix et alertes, Apparence (thème par défaut, sombre ou clair, dans sa propre fenêtre), L’application (vérifier les mises à jour…). La surveillance en arrière-plan vérifie les prix plusieurs fois par jour et envoie une seule notification de baisse (application ouverte : bandeau dans l’application seulement). Retrouvez cette visite à tout moment dans « Comment ça marche ». Un souci ou une idée ? Le bouton « Support », en haut de l’écran, vous permet de nous écrire par mail : pour un problème, vous voyez ce qui sera envoyé (version, erreurs récentes, aucune donnée personnelle).', ['reglages', 'theme']),
  _Diapo('Mettre Panieco à jour', 'Un bandeau « Mettre à jour » apparaît quand une version est disponible : un appui suffit. Vous pouvez aussi vérifier à la main : Réglages › Vérifier les mises à jour de Panieco. Android : autorisez Panieco une seule fois (un bouton vous y mène), puis confirmez « Installer ». Windows : tout se fait seul. Vos données sont gardées, et une fenêtre vous résume les nouveautés au premier lancement.', ['maj1', 'maj3', 'maj2']),
];

/// Visite guidée. [intro] : écran d’accueil avec « Faire la visite » / « Passer et configurer ».
class Tuto extends StatefulWidget {
  final bool intro;
  final VoidCallback onFini;
  const Tuto({super.key, required this.onFini, this.intro = false});
  @override
  State<Tuto> createState() => _TutoState();
}

class _TutoState extends State<Tuto> {
  late bool _accueil = widget.intro;
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final Widget corps = _accueil ? _accueilEcran() : _diapo();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: corps),
        ),
      ),
    );
  }

  Widget _accueilEcran() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SvgPicture.asset('assets/logo.svg', height: 96),
          const SizedBox(height: 24),
          const Text('Bienvenue sur Panieco', textAlign: TextAlign.center, style: TextStyle(fontSize: T.grand, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Text('Voulez-vous faire une visite rapide (1 minute)\u00A0?', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: T.sous)),
          const SizedBox(height: 24),
          BoutonPlein('Faire la visite', onTap: () => setState(() => _accueil = false)),
          BoutonPlein('Passer et configurer', contour: true, onTap: widget.onFini),
        ]),
      );

  Widget _diapo() {
    final d = _diapos[_i];
    final dernier = _i == _diapos.length - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(key: const Key('tuto-passer'), onPressed: widget.onFini, child: Text(widget.intro ? 'Passer' : 'Fermer')),
        ]),
        Expanded(child: _Images(key: ValueKey(_i), images: d.images)),
        const SizedBox(height: 12),
        Text(d.titre, textAlign: TextAlign.center, style: TextStyle(color: C.orange, fontSize: T.titre, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 130),
          child: SingleChildScrollView(child: Text(d.texte, textAlign: TextAlign.center, style: const TextStyle(fontSize: T.texte))),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var k = 0; k < _diapos.length; k++)
            Container(margin: const EdgeInsets.all(3), width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: k == _i ? C.orange : C.muted.withValues(alpha: .4))),
        ]),
        Row(children: [
          Expanded(child: Opacity(opacity: _i == 0 ? .35 : 1, child: BoutonPlein('Précédent', contour: true, onTap: _i == 0 ? null : () => setState(() => _i--)))),
          const SizedBox(width: 10),
          Expanded(child: BoutonPlein(dernier ? 'Terminer' : 'Suivant', onTap: dernier ? widget.onFini : () => setState(() => _i++))),
        ]),
      ]),
    );
  }
}

/// Une ou deux captures : on balaie pour passer de l’une à l’autre.
class _Images extends StatefulWidget {
  final List<String> images;
  const _Images({super.key, required this.images});
  @override
  State<_Images> createState() => _ImagesState();
}

class _ImagesState extends State<_Images> {
  int _p = 0;
  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: PageView(
              onPageChanged: (v) => setState(() => _p = v),
              children: [for (final n in widget.images) Image.asset('assets/tuto/$n.png', fit: BoxFit.contain)],
            ),
          ),
        ),
        if (widget.images.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var k = 0; k < widget.images.length; k++)
                Container(margin: const EdgeInsets.all(3), width: 18, height: 4, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: k == _p ? C.orange : C.muted.withValues(alpha: .4))),
              const SizedBox(width: 6),
              Text('balayez', style: TextStyle(color: C.muted, fontSize: T.petit)),
            ]),
          ),
      ]);
}

/// Dernier écran du premier lancement : Panieco est en cours de développement, le bouton Support aide à l'améliorer.
class EcranDeveloppement extends StatelessWidget {
  final VoidCallback onFini;
  const EcranDeveloppement({super.key, required this.onFini});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.construction_rounded, color: C.orange, size: 56),
                  const SizedBox(height: 16),
                  const Text('Une application en construction', textAlign: TextAlign.center, style: TextStyle(fontSize: T.grand, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  const Text('Panieco est encore en phase de développement : il peut y avoir des bugs, des soucis ou des choses qui ne fonctionnent pas comme prévu.', textAlign: TextAlign.center, style: TextStyle(fontSize: T.texte)),
                  const SizedBox(height: 16),
                  const Text('N’hésitez pas à utiliser le bouton Support, en haut de l’écran, pour nous envoyer par mail les informations d’un bug. Vos idées et vos questions sont aussi les bienvenues.', textAlign: TextAlign.center, style: TextStyle(fontSize: T.texte)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.support_agent_rounded, color: C.orange), SizedBox(width: 8), Text('Support', style: TextStyle(color: C.orange, fontWeight: FontWeight.w600))]),
                  ),
                  const SizedBox(height: 16),
                  Text('Chaque retour améliore l’application pour tous les utilisateurs. Merci !', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: T.texte)),
                  const SizedBox(height: 12),
                  BoutonPlein('J’ai compris', key: const Key('dev-ok'), onTap: onFini),
                ]),
              ),
            ),
          ),
        ),
      );
}
