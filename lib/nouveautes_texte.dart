/// Notes de la version installée, EMBARQUÉES dans le code (plus d'asset à oublier). À mettre à jour à chaque version,
/// avec la même version que `versionApp` ; recopier depuis NOTES-VERSION.md.
const notesVersionInstallee = r'''
version: 1.8.4
### Corrections
- **Notifications** : application ouverte, plus de doublon (bandeau seulement) ; en arrière-plan, une seule notification qui remplace la précédente, et une baisse déjà annoncée n'est pas répétée. La surveillance tourne plusieurs fois par jour et Réglages › Alertes indique sa dernière vérification.
- **Bandeaux** : aux couleurs du thème (Par défaut, Sombre, Clair), flottants et arrondis.
- **Tailles** : le graphe de prix suit la taille du texte ; deux tailles d'icônes seulement ; « Favoris » a la même hauteur que « Tous les rayons ».
- **Plan** : le conseil « 2 magasins suffisent » est retiré (il pouvait tromper quand des prix manquent).
- **Faux doublons** : « Pâtes » et « Pâté », ou « Puzzle 1000 pièces » et « Puzzle 6000 pièces », ne sont plus proposés à la fusion.
- **Trajet à pied ou mixte** : le carburant n'est plus compté à pied, ni en mixte quand tout se fait à pied.
- **Trajet recalculé** : il suit maintenant le départ, le mode et « Marcher jusqu'à ».
- **Magasins maximum** : le plan respecte toujours ce réglage et explique quand le gain minimum écarte un magasin.
- **Changement de pays** : vos enseignes sont gardées et chaque pays a son propre carnet de prix.
- **Magasins proches instantanés** : la liste des supermarchés de France et de Belgique est intégrée à Panieco (données OpenStreetMap). Plus d'attente ni de serveur surchargé, et ça marche sans connexion ; la carte et les positions restent les mêmes. Un magasin sans adresse indique « Près de » la localité la plus proche.
- **Carte des Réglages** : elle se recentre sur la nouvelle adresse.
- **Liste compacte** : un produit décoché redevient une petite tuile comme les autres ; coché, il devient une carte avec quantité et prix. Un appui long ouvre « Modifier ».
- **Quantités** : pas de 0,1 pour les kg et litres, et saisie directe.
- **Prix manquants** : une ligne indique combien de produits n'ont pas de prix, à la place de la carte « Un seul magasin ou plusieurs ? ».
- **Android et assistant** : plantage au lancement d'une version intermédiaire, fenêtre Nouveautés et « Revoir l'assistant » corrigés.

### Nouveautés
- **Listes modèles** : créez des listes toutes faites (« semaine type »), renommez-les, modifiez-les et ajoutez-les à la Liste en un geste. Vous pouvez aussi garder la Liste actuelle comme modèle en fin de courses.
- **Parcours en étapes** : la carte du trajet est remplacée par « Étape 1, Étape 2… » avec distance et durée selon le mode choisi, et la navigation Maps ou Waze.
- **Foyer en direct** : quand vous êtes connectés, les ajouts passent sans demande ; hors connexion, vos ajouts vous sont demandés à la reconnexion et les changements des autres sont appliqués d'office.
- **Fiche depuis la Liste** : un bouton sur chaque produit ouvre sa fiche, avec le lien vers la page du produit chez le magasin (ou une recherche sur son site), pour voir exactement de quel produit il s'agit.
- **Favori en un geste** : l'étoile ☆ est sur chaque produit de la Liste, sans ouvrir la fiche.
- **Fiche produit plus riche** : rayon, contenu, dernier relevé, prix par magasin et lien vers la page du produit chez le magasin (ou une recherche sur son site).
- **Offres plus claires** : seuls les magasins qui ont des offres sont affichés ; les autres sont regroupés dans « Sans offre cette semaine ».
- **Importer une page web** : dans Prix et produits › Ajouter un produit ou un prix. Lien https public, choix du magasin, écran de contrôle (corriger ou retirer chaque ligne), promos créées dans Offres avec leurs dates ; l'ancien prix reste dans l'historique. Si le site refuse, vous pouvez coller le texte de la page.
- **Mise à jour des offres unifiée** : une seule mise à jour avec une carte d'état par source dans l'onglet Offres. Elle se relance seule si vous changez l'adresse, le pays, le rayon ou vos enseignes.
- **Animation du panier** : « Actualiser maintenant » affiche l'animation 15 secondes au plus, puis la carte d'état prend le relais ; le logo tourne tant que ça continue.
- **Une seule notification** : à la fin de la mise à jour, pour la Liste, les favoris et les produits suivis, avec l'icône Panieco.
- **Belgique : promos Lidl et Aldi** : les offres de lidl.be et aldi.be sont lues automatiquement, comme en France.
- **Prix normaux (Open Prices)** : Panieco lit aussi les prix hors promotion autour de votre adresse, pour vos enseignes.
- **Alimentation seulement** : consoles, vêtements ou meubles ne sont plus importés. « Supprimer… » sur un doublon retire le produit pour de bon.
- **Plan de courses mieux rangé** : « Calculer le trajet » en premier, boutons Partager, Sauvegardes et Courses terminées dans le plan, section Navigation.
- **Carte du trajet** : un bouton recentre la vue sur la maison avec tous les magasins.
- **Texte cohérent** : une seule police et cinq tailles ; « Taille du texte et des icônes » les agrandit ou les réduit (Moyen par défaut).
- **Nouvelle fenêtre Nouveautés** : une question, puis deux onglets (Nouveautés, Corrections). Elle reste dans Réglages.
- **Foyer : vous gardez la main** : un autre appareil vous propose ses ajouts et retraits au lieu de modifier votre liste.
- **Unités** : kg, g, L, dL, cL, mL ou pièce, avec un pas adapté ; le plan convertit tout seul.
- **Réglages mieux rangés** : quatre rubriques ; le thème et les alertes ont leur propre fenêtre.
- **Surveillance quotidienne Android** : une fois par jour, même application fermée, Panieco actualise les prix et prévient d'une baisse ou d'une nouvelle version.
- **Licence** : code en « source disponible » (PolyForm Noncommercial 1.0.0) : usage personnel libre, revente interdite.
''';
