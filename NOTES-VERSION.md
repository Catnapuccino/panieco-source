# Notes de version à publier sur GitHub (modèle : une section par version)

> Règle : chaque release GitHub contient deux parties, « Corrections » et « Nouveautés », en français simple.
> Ce brouillon est mis à jour à chaque ajout ; le texte final de la 1.8.0 est copié dans la description de la release.

## Panieco 1.8.4

> Regroupe les versions 1.8.1 à 1.8.3 (non publiées) : on passe directement de la 1.8.0 à la 1.8.4.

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

## Panieco 1.8.0

### Corrections
- **Mise à jour des promos sur PC** : l'erreur « certificat refusé » (antivirus ou pare-feu qui inspecte les connexions) est corrigée. L'application passe maintenant par l'outil réseau de Windows, sans jamais désactiver la sécurité.
- **Mise à jour de l'application** : si Android n'autorise pas encore l'installation, Panieco l'explique et ouvre directement le bon réglage, puis reprend tout seul.
- **Liste** : toucher un produit dans la recherche ne l'ajoute plus par erreur ; seul le « + » l'ajoute.

### Nouveautés
- **Une fiche pour chaque produit** : depuis la Liste, touchez un produit pour voir son prix dans chaque magasin (le moins cher en premier), puis « Voir dans le rayon ».
- **Modifier un produit** (nom, rayon, icône, fusion avec un doublon, suppression de ses prix) dans « Prix et produits » et depuis la fiche.
- **Historique et graphique de prix** : la courbe du prix dans chaque magasin.
- **Alertes de baisse de prix** : notification sur Android (et message dans l'application) quand un produit de votre Liste, ou suivi, devient moins cher. Se coupe dans Réglages.
- **Un seul magasin ou plusieurs ?** Sous le total du plan, comparaison avec « tout chez un seul magasin », trajet et carburant compris.
- **Foyer par QR code** : un appareil crée le foyer, l'autre scanne le QR code (plus rien à saisir). Liste des membres, « X a rejoint le foyer », envoi automatique à chaque changement (Liste, panier coché, prix), reprise après une coupure, bouton « Synchronisation manuelle ». Réglages, promos et lieux ne sont jamais partagés.
- **Support** : « Voir ce qui sera envoyé » (version, appareil, dernières erreurs, aucune donnée personnelle).
- **Partager la Liste** par SMS, WhatsApp ou copier le texte.
- **Dictée vocale** (Android) : bouton micro dans la Liste, vous vérifiez les produits avant de les ajouter.
- **Widget Android** : ce qu'il reste à acheter, sur l'écran d'accueil.
- **Hors ligne plus clair** : le bandeau indique de quand datent les prix, et tout continue de fonctionner.
- **Démarrage un peu plus rapide.**
- **Trois thèmes** : Par défaut (ardoise et orange), Sombre et Clair, à choisir à la configuration de départ et dans Réglages.
- **Fenêtre « Nouveautés »** : après une mise à jour, une fenêtre résume les corrections et nouveautés, une seule fois.
- **Tutoriel mis à jour** avec toutes les nouveautés.
