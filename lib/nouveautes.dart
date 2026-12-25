/// nouveautés affichées dans Réglages › Aide › À propos › Version (la plus récente d'abord) : une entrée par groupe de versions,
/// à compléter à chaque publication
const kNews = <(String, List<String>)>[
  ('Version 415', ['Nouveau logo : le chat noir sur fond rouge sombre.']),
  ('Version 414', ['Nouveau clavier sur la télé : plus lisible, symboles à part, raccourcis d\'adresse et touches de la télécommande.', 'Un film terminé revient à sa fiche.', 'Message plus clair quand le serveur est injoignable.']),
  ('Version 413', [
    'Réglages simplifiés : les options techniques et les doublons sont retirés.',
    'Le pays des droits TV se règle dans les réglages Sport.',
    'Traductions corrigées.',
  ]),
  ('Version 412', [
    'Fiche et lecteur : l’heure à laquelle le film se termine.',
    'Premium : mode cinéma au lancement d’un film ; à la fin, trois titres à voir ensuite.',
    'Premium à la télé : le fond de l’accueil prend la couleur de l’image affichée.',
  ]),
  ('Version 411', [
    'Android : la qualité d’affichage se choisit au premier lancement ; à la télé, les 3 niveaux sont côte à côte.',
    'Fond de l’appli sans grain.',
    'Premium : écran de pause avec le titre et le résumé, quelques secondes après une pause.',
    'Premium à la télé : à l’accueil, logo du titre, lueur à la couleur de l’image et fondu d’un titre à l’autre ; reflet de lumière sur l’affiche sélectionnée ; fiche qui apparaît en cascade.',
    'Premium au téléphone : l’image du haut défile en profondeur.',
    'Télé : le curseur est sur le premier choix dès l’arrivée sur l’écran du compte, et un bouton blanc sélectionné est entouré d’un anneau bien visible.',
    'Petite playlist M3U : les films et séries choisis sont cochés au premier lancement ; un accueil sans films ni séries explique pourquoi et mène aux chaînes.',
    'Plus fluide sur les petites télés : logos et cases de chargement plus légers, fiche et recherche plus rapides sur les gros catalogues.',
    'Premium : reflet qui glisse sur les cases de chargement.',
    'Premium à la télé : plus stable et plus fluide (plus de flou d’arrière-plan sous la barre d’onglets ni derrière les fenêtres).',
    'Grilles : quand les filtres ne laissent rien, un bouton les réinitialise ; Sport : « Réessayer » si les matchs ne se chargent pas.',
    'Textes restés en français traduits (filtres, fonds, confidentialité, lecteur, sport, test de la source).',
  ]),
  ('Version 410', [
    'Android : nouveau réglage « Qualité d’affichage » (Léger, Standard, Premium), avec le niveau recommandé pour ton appareil.',
    'Les bandes-annonces sont retirées.',
    'Textes restés en français traduits dans les autres langues.',
  ]),
  ('Version 409', [
    'Télé : sous les commandes du lecteur, les épisodes suivants se devinent ; ↓ les fait monter.',
    'Épisodes sans titre : « Saison 2 - Épisode 1 » avec l’image de la série.',
  ]),
  ('Version 408', [
    'Télé : dans le lecteur, les épisodes s’affichent en vignettes en bas de l’écran.',
    'Télé : fiche série, les noms d’épisodes ne sont plus coupés.',
  ]),
  ('Version 407', [
    '« Continuer à regarder » : une seule carte par série.',
    'Télé : en descendant du menu, le curseur arrive sur la première affiche.',
  ]),
  ('Version 406', [
    'Télé : images et grand visuel plus légers, pour une navigation plus fluide.',
  ]),
  ('Version 405', [
    'Playlist M3U : les titres qui contiennent des virgules ne sont plus coupés.',
    'Séries : un épisode terminé choisi dans la liste repart du début, et la fiche reste à jour après un changement d’épisode.',
    'Télé : le curseur ne se perd plus au retour d’une série ni à la fin d’un épisode.',
  ]),
  ('Version 404', [
    'Télé : fiche série avec les épisodes en rangée ; en descendant, le curseur est déjà sur l’épisode à reprendre.',
    'Télé : pendant un épisode, la touche ↓ ouvre la liste des épisodes sans quitter la vidéo.',
    'Télé : les pages Films et Séries ont le même grand visuel que l’accueil.',
    'Télé : la rangée « Continuer » de la Google TV garde la série après un épisode terminé (épisode suivant).',
  ]),
  ('Version 403', [
    'Séries : chaque épisode a sa coche « vu » (automatique à la fin, ou appui long). « Déjà vu » sur la série demande confirmation avant de tout cocher.',
    'Séries : après 3 épisodes sans toucher à rien, « Continuer à regarder ? » s’affiche et la lecture attend ta réponse. Sinon l’enchaînement va jusqu’au bout de la série.',
    'Séries : l’épisode suivant est aussi proposé en revisionnage et après une reprise depuis l’accueil de la télé.',
    'Les titres terminés ne chassent plus les films en cours de « Continuer à regarder ».',
  ]),
  ('Version 402', [
    'Séries : la fiche propose l’épisode suivant (celui de « Continuer à regarder ») et ouvre la bonne saison, au lieu de revenir à l’épisode 1.',
  ]),
  ('Version 401', [
    'Télé : à l\'arrivée sur l\'accueil, le grand visuel montre le premier titre de la première rangée (et non plus le dernier ajout du fournisseur).',
  ]),
  ('Version 400', [
    'iPhone et iPad : nouvel habillage façon iOS 26. Fiche avec grande image qui s\'étire, titre centré, gros bouton Lecture qui montre la reprise, épisodes en cartes et bloc « Infos » ; on la ferme en la tirant vers le bas.',
    'Lecteur : commandes en verre (fermer, son, lecture, ±10 s), barre de progression fine à faire glisser, « En direct » avec l\'avancement du programme.',
    'Accueil : grand titre sur un bord flou, « Continuer à regarder » en grandes cartes avec l\'image du film, appui long sur une affiche : menu en verre avec aperçu. Fenêtres du bas flottantes et lisibles.',
    'Réglages : les interrupteurs des sous-pages bougent bien quand on les touche.',
  ]),
  ('Version 399', [
    'Films et épisodes : démarrage en 2 s et reprise bien plus rapide après une coupure ; débit et temps restant affichés pendant le chargement.',
    'Lecteur : pincer pour remplir l\'écran, glisser de haut en bas pour le volume, son qui continue écran verrouillé.',
    'Affiches : appui long pour lire ou ajouter à ma liste ; l\'affiche grandit jusqu\'à la fiche.',
    'iPad et paysage : accueil avec grand visuel. Verre liquide sur le lecteur et les menus.',
    'Aussi : sport plus rapide, épisode suivant dans « Continuer à regarder », épisodes avec image et résumé, listes M3U, autres langues.',
  ]),
  ('Version 246', [
    'Android TV : la bannière de l\'accueil montre le chat seul sur le fond dégradé, sans le carré visible autour.',
  ]),
  ('Version 243', [
    'Android TV / Google TV : « Continuer à regarder » de MinouFlix apparaît dans la rangée de l\'accueil de la télé ; un clic rouvre le film ou l\'épisode à sa position.',
  ]),
  ('Version 242', [
    'Déjà vu : une rangée sur l\'accueil avec tous les films et séries terminés (90 % ou plus ; une série est vue quand son dernier épisode l\'est), et un bouton « Déjà vu » sur chaque fiche pour le marquer à la main. Synchronisé avec le compte.',
    'Bandes-annonces : plus jamais d\'autre appli ouverte sur la télé (Downloader), un message à la place ; un relais de secours est essayé avant d\'abandonner.',
  ]),
  ('Version 241', [
    'PC : tuiles Sport plus grandes, flèches gauche / droite sur chaque rangée (et glisser à la souris) pour ne plus voir la dernière carte coupée, fond fixe et rangées moins nombreuses en mémoire pour une application plus fluide.',
  ]),
  ('Version 240', [
    'Synchro : les échecs ne sont plus silencieux (journal), et la liste des sources se met à jour d\'elle-même quand une source est retirée depuis un autre appareil.',
  ]),
  ('Version 239', [
    'Sport : toucher un match ouvre toujours la liste des chaînes possibles (la meilleure en premier, avec l\'heure du programme) au lieu de lancer une chaîne d\'office.',
    'Sport : la puce « En direct » n\'affiche plus le nombre de matchs.',
    'Sport : quand il n\'y a rien à afficher pour tes équipes, l\'écran donne la date de leur prochain match.',
  ]),
  ('Version 238', [
    'Sport : ruban de jours pour sauter à une date (téléphone), puce « En direct » (barre latérale sur la télé), scores en direct mis à jour chaque minute, appui long sur un match pour suivre une équipe.',
    'Sport, détail d\'un match : halos aux couleurs des clubs, chronologie à deux côtés (domicile à gauche, extérieur à droite), statistiques en barres comparées, onglets Résumé / Statistiques.',
  ]),
  ('Version 237', [
    'Sport : les matchs terminés n\'affichent plus « Terminé » ni la coche, le score suffit et les noms ont plus de place.',
    'Animation d\'ouverture : plus de soulignement jaune sous MinouFlix, et le chat est plus vivant (il tombe et rebondit, queue, yeux et oreille plus rapides) et fait un clin d\'œil.',
  ]),
  ('Version 236', [
    'Démarrage : animation d\'ouverture de 2,8 secondes (le chat apparaît, MinouFlix se révèle, un reflet passe) pendant que l\'accueil se prépare derrière ; il apparaît ensuite d\'un coup.',
  ]),
  ('Version 235', [
    'Accueil : au démarrage, des rangées grisées de la bonne taille tiennent la place du Top 10, de À l\'affiche, du Sport et des derniers ajouts. Le contenu arrive dedans sans que la page saute.',
  ]),
  ('Version 234', [
    'Sport : l\'onglet s\'affiche tout de suite avec les derniers matchs connus (gardés sur l\'appareil), puis se met à jour tout seul dès que les nouveaux scores arrivent.',
  ]),
  ('Version 233', [
    'Sport : un match (Ligue des champions, etc.) ne disparaît plus quand le serveur de scores répond mal ; chaque jour est redemandé une fois et les matchs déjà connus sont gardés.',
  ]),
  ('Version 232', [
    'Télé : la carte Sport de l\'accueil est de nouveau alignée avec son cadre de sélection.',
    'Réglages : « Envoyer un retour » s\'affiche en entier ; « Déconnexion » montre directement les choix de déconnexion et de suppression.',
    'Sport : moins de matchs chargés d\'un coup (8 jours au lieu de 14), donc un onglet plus rapide à ouvrir, surtout sur la télé.',
  ]),
  ('Version 231', [
    'Sport : bouton rapide « Scores affichés / masqués » en haut de l\'onglet (barre latérale sur la télé) pour éviter les spoils ; il cache aussi les scores des matchs en direct.',
  ]),
  ('Version 230', [
    'Sport : nouveau look des matchs. Bande et halos aux couleurs des deux clubs, scores plus grands en chiffres réguliers, pastille « direct » qui pulse, barre de progression du match, « dans 12 min » avant le coup d\'envoi.',
    'Sport : les logos des clubs sont chargés plus légers (moins de mémoire, surtout sur les petites télés).',
  ]),
  ('Version 229', [
    'Réglages : le pays des droits TV est dans Langues ; « Déconnexion et suppression » est tout en bas ; le doublon « Synchronisation » est retiré.',
    'Écran d\'accueil : l\'ordre choisi est enfin respecté pour toutes les rangées, Top 10 compris (il restait toujours en haut).',
    'Trakt est retiré de l\'appli.',
  ]),
  ('Version 228', [
    'Réglages réorganisés en 7 rubriques : Profil et compte (synchro, Trakt, connecter une télé, déconnexion), Lecture, Langues, Contenu, Personnaliser, Aide et dépannage, À propos.',
    'Le pays des droits TV est avec le sport ; le cache et « Refaire la configuration » sont dans Aide et dépannage ; Nouveautés est directement dans À propos.',
    'Réglages télé : l\'image du direct annonce bien « Matériel (recommandé) » ; le tampon propose 8 choix au lieu de 19 ; « Chaînes masquées » n\'apparaît que s\'il y en a.',
    'Trakt de nouveau accessible (Profil et compte).',
  ]),
  ('Version 227', [
    'Synchro : une source supprimée sur un appareil ne revient plus depuis le compte, et disparaît des autres appareils.',
    'Synchro : profils ajoutés, renommés ou supprimés sur un appareil, suivis sur les autres (jusqu\'ici seulement à la première connexion).',
  ]),
  ('Version 226', [
    'Aide : conseil si la source est injoignable alors que la connexion marche (iPhone : désactiver le Relais privé iCloud et les VPN, qui font refuser la connexion par beaucoup de fournisseurs). Même conseil dans les messages d\'erreur.',
    'Moins de tentatives en rafale quand le fournisseur coupe la connexion.',
  ]),
  ('Version 225', [
    'Quand le fournisseur coupe la connexion (abonnement utilisé ailleurs), l\'appli l\'explique en clair et propose de remplacer l\'autre appareil avant la lecture.',
  ]),
  ('Version 224', [
    'Test de la source : quand le fournisseur ne répond pas, un test de connexion directe indique si le serveur coupe avant ou après la demande.',
  ]),
  ('Version 223', [
    'Source à un seul écran : le message « un autre appareil est en cours de lecture » s\'affiche aussi pour les films et séries (il manquait).',
    'Quand une lecture échoue, le journal garde le détail donné par le lecteur.',
    'Si le serveur refuse l\'ouverture d\'un flux, l\'appli réessaie seule plusieurs fois (autres identités, puis pauses) avant d\'afficher une erreur.',
  ]),
  ('Version 222', [
    'Lecteur iPhone : les boutons de l\'écran d\'erreur et du lecteur répondent de nouveau (le toucher de l\'écran ne les recouvre plus).',
    'Plus de faux message « Son relancé » quand le serveur n\'envoie rien.',
    'Si le serveur refuse l\'ouverture d\'un flux, l\'appli réessaie aussitôt avec une autre identité de lecteur IPTV.',
  ]),
  ('Version 221', [
    'Aide et dépannage › Refaire la configuration : une flèche de retour permet de quitter sans rien changer.',
    'Fournisseur : si le serveur coupe la connexion, l\'appli réessaie seule avec une autre identité de lecteur IPTV et retient celle qui marche.',
  ]),
  ('Version 220', [
    'Connexion au fournisseur : l\'appli se présente comme un lecteur IPTV courant (certains serveurs refusent les clients inconnus).',
  ]),
  ('Version 219', [
    'Lecteur : commandes et statistiques décalées pour ne plus passer sous l\'encoche de l\'iPhone.',
    'Le journal note le temps de démarrage de chaque lecture.',
    'Source à un seul écran : si un autre appareil est déjà en lecture, un message demande de confirmer avant de lancer ; une fois validé, l\'autre s\'arrête.',
  ]),
  ('Version 218', [
    'Lecteur iPhone / iPad : mêmes commandes que sur la télé (toucher l\'écran pour les afficher, barre de progression tactile).',
    'Boutons « Sur la télé » retirés.',
    'Si ta source n\'autorise qu\'un écran, un message propose de remplacer l\'autre appareil en lecture.',
  ]),
  ('Version 217', [
    'Réglages › Contenu : « Actualisation automatique » (12 h, 1 jour, 3 jours, 1 semaine, ou à la main). Le catalogue en cache s\'affiche tout de suite, la mise à jour n\'a lieu que passé ce délai.',
    'Appareils à peu de mémoire : l\'appli adapte seule son niveau (léger, très léger) et réduit ses caches.',
    'Le journal note maintenant la fluidité et la mémoire (Aide › Voir le journal) pour repérer les lenteurs.',
  ]),
  ('Version 216', [
    'Fond d\'écran : même rendu sur iPhone, Android et PC.',
  ]),
  ('Version 215', [
    'Compte : « Mot de passe oublié ? » sur l\'écran de connexion (lien reçu par e-mail : l\'appli s\'ouvre pour choisir le nouveau mot de passe).',
  ]),
  ('Version 213', [
    'Retirer un titre de « Continuer à regarder » se synchronise maintenant avec tes autres appareils.',
    'Synchronisation : la liste, la reprise et les playlists de chaque profil et de chaque source suivent maintenant (avant, seul le profil d\'origine).',
    'Synchronisation : les réglages partent dès que tu quittes les Réglages ou que l\'appli passe en arrière-plan.',
  ]),
  ('Version 212', [
    'Télé : retirer un titre de « Continuer à regarder » place la sélection sur le titre suivant (plus de retour à l\'accueil).',
    'Plateformes : fin du clignotement des logos (HBO Max, Starz).',
  ]),
  ('Version 211', [
    'Direct (télé) : ↑ ne fait plus perdre la sélection (les commandes cachées du lecteur la volaient).',
    'Sélection à deux tons (blanc et noir, lisible même en cas de daltonisme) : visible sur les affiches et logos clairs.',
    'Plateformes : plus de clignotement sur HBO Max et Starz ; « Tout voir » toujours présent.',
    'Démarrage : le chat bouge (respire, cligne des yeux, remue la queue et l\'oreille).',
  ]),
  ('Version 210', [
    'Télé : la sélection est maintenant visible sur les studios (logos clairs) et sur « Reprendre ».',
    'Studios : Marvel et DC toujours dans la liste rapide.',
    'Direct (télé) : ↑ garde la sélection sur le lecteur.',
    'Reprise : le lecteur surveille 25 s et replace la lecture au temps enregistré si le flux repart de zéro.',
    'Nouvel écran de démarrage : chat animé, barre de chargement et petites phrases.',
  ]),
  ('Versions 207 à 209', [
    'Films et séries : les 10 principales plateformes et les 10 principaux studios, avec leur logo ; « Tout voir » ouvre la liste complète (plus de 40 plateformes : Max, OCS, Crunchyroll, Hulu, Arte, France.tv, M6+…).',
    'La recherche trouve aussi les plateformes et les studios ; la recherche d\'un acteur est plus rapide.',
    'Changer de version (4K, HD…) reprend au même endroit.',
    'Affiche absente chez le fournisseur : remplacée par celle de TMDB.',
    'Direct (télé) : ↑ ne fait plus disparaître la sélection ni la barre.',
    'Sport (télé) : plus de flèches devant les compétitions.',
    'Reprise de lecture corrigée : le film repart bien à l\'endroit enregistré, sans faux message « Lecture impossible » pendant le chargement.',
    'Fiche du film : « Depuis le début » à côté de « Reprendre », bouton Version plus compact.',
    'Tampon réglable directement depuis « Plus » dans le lecteur.',
    'Télé : plus d\'envoi par e-mail ni de copie du journal (inutiles sans clavier ni messagerie).',
    'Nouveautés dans À propos.',
  ]),
  ('Versions 205 et 206', [
    'Aide › Ton avis : envoie un problème, une idée ou une recommandation (avec les infos techniques si tu veux).',
    'Télé : la barre d\'avancement se sélectionne (↑ depuis les boutons) et se règle avec ← →.',
    'Télé : le bouton Retour de la barre quitte vraiment le lecteur ; → sur l\'engrenage ne descend plus ; → dans Réglages arrive en haut du panneau.',
    'Son : les films dont la piste par défaut est en Dolby TrueHD (souvent les 4K) n\'ont plus un silence complet : une piste lisible est choisie seule.',
    'Son : les modes Cinéma, Nuit et Dialogues sont refaits ; ils coupaient le son sur certains appareils.',
    'Le journal s\'ouvre sur les lignes les plus récentes.',
  ]),
  ('Version 204', [
    'Compte : les réglages de chaque profil et la version choisie pour chaque film sont synchronisés.',
  ]),
  ('Versions 202 et 203', [
    'Lecteur iPhone : les commandes (lecture, pause, avance, barre) sont de retour.',
    'Fond de l\'appli au choix (Réglages › Personnaliser), identique sur tous les écrans et synchronisé.',
    '« Continuer à regarder » ouvre d\'abord la fiche ; l\'appui long demande confirmation avant de retirer.',
    'Titres en thaï, arabe, chinois… remplacés par leur nom dans ta langue quand il existe.',
    'Doublons de films (même affiche, noms différents) fusionnés.',
    'Lecteur : « Son » regroupe audio, sous-titres, mode son et synchro ; les statistiques sont dans « Plus ».',
  ]),
  ('Version 201', [
    'Lecture en plein écran dès le lancement (iPhone, iPad, Android).',
    'Statistiques de lecture : réseau, tampon, images perdues…',
    'Le calage du son est retenu d\'un film à l\'autre.',
    'Choix de la version (4K, HD, langue, source) pour les films et les séries ; « Wonka » et « Wonka 4K » ne font plus qu\'un.',
  ]),
];

/// Android : une seule version affichée, « 1.0 », avec les fonctions et les points forts de l'appli
const kAndroidV1 = <(String, List<String>)>[
  ('Version 1.0 · Fonctionnalités', [
    'Films, séries et direct réunis, avec affiches, résumés et casting.',
    'Ta propre source IPTV : Xtream ou playlist M3U. MinouFlix ne fournit aucune chaîne ni aucun contenu.',
    'Guide des programmes (EPG), retour en arrière sur le direct et rattrapage quand ton fournisseur le propose.',
    'Onglet Sport : matchs, scores en direct, classements et statistiques, avec les chaînes qui diffusent chaque match.',
    'Reprise de lecture, « Continuer à regarder », épisode suivant automatique, passer l\'intro.',
    'Plusieurs versions d\'un film (4K, HD, langue) : changement de version directement dans le lecteur.',
    'Chaînes en favori, listes perso (« Ma liste », playlists), « Déjà vu ».',
    'Plusieurs profils, mode enfant protégé par un code.',
    'Compte facultatif : liste, reprise et réglages synchronisés sur tous tes appareils ; identifiants IPTV chiffrés.',
    'Connexion de la télé en scannant un QR code depuis ton téléphone.',
    'Son : synchronisation audio, mode nuit, dialogues renforcés ; sous-titres en ligne.',
    'Recherche par titre, acteur ou à la voix.',
    'Pensé pour la télécommande sur Android TV, et pour le téléphone et la tablette.',
  ]),
  ('Points forts', [
    'Rapide et fluide, même sur un petit boîtier : fond d\'écran allégé, rangées à la demande, démarrage sans attente.',
    'Reprise automatique après une coupure réseau, tampon qui s\'adapte, message clair quand le fournisseur est lent.',
    'Aucune publicité, aucun pistage, aucune donnée vendue.',
    'Interface soignée : sombre, lisible à trois mètres, animations douces.',
    'Respect de ta vie privée : tes identifiants restent chiffrés avec ton mot de passe, illisibles par le serveur.',
    'Tu gardes la main : tout se règle dans l\'appli, et tu peux supprimer ton compte et tes données à tout moment.',
  ]),
];
