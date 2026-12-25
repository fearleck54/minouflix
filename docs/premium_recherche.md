# Premium : ce que font les grandes applis (recherche du 24/12/2026)

Sources : guide Apple « Focus and selection » (tvOS), guide Android TV « Focus system », annonces de Netflix (refonte TV 2025, couleurs reprises de l'affiche), annonces d'Apple pour tvOS 26 (affiches verticales, Liquid Glass sur les commandes du lecteur), série Smashing Magazine « Designing for TV », guides d'utilisation de TiviMate, observation des applis Disney+, Canal+, HBO Max et Prime Video.

Légende de la colonne MinouFlix : ✅ déjà là · 🆕 ajouté en Premium (d5de2af) · ⏳ pas fait.
Coût sur une télé de 1,9 Go : faible / moyen / élevé.

## Accueil et rangées

| Idée | Qui | MinouFlix | Coût 1,9 Go | Remarque |
|---|---|---|---|---|
| Grand visuel du titre sélectionné en haut, rangées dessous | Netflix, Disney+, Apple TV, Prime | ✅ (accueil « cinéma ») | faible | une seule image réduite, chargée à l'arrêt du curseur |
| Logo du titre à la place du texte | tous | 🆕 accueil télé (déjà sur les fiches) | faible | logo sombre passé en blanc, texte si pas de logo |
| Fondu enchaîné d'un titre à l'autre + texte qui monte | Netflix, Apple TV | 🆕 | faible | 2 images en mémoire pendant 0,45 s |
| Couleur d'ambiance reprise de l'image | Netflix (2025), Apple TV | 🆕 lueur en haut de l'accueil télé | faible | dégradé simple, image décodée sur 12 px |
| Zoom lent sur le grand visuel (Ken Burns) | Apple TV, Disney+ | ✅ Premium | faible | |
| Sélection fixe à gauche, la rangée glisse dessous | Netflix, Apple TV | ✅ | — | |
| Badge « Nouveau » / « Nouvel épisode » | Netflix, HBO Max | ✅ affiches · 🆕 grand visuel | faible | |
| Top 10 avec grands chiffres | Netflix | ✅ | — | |
| Rangées « Parce que tu as regardé… » | Netflix | ✅ (« Plus comme ça », goûts) | — | |
| Bandes-annonces en lecture automatique | Netflix, Disney+, Prime | ⏳ refusé | — | retirées volontairement ; un 2e flux serait interdit par les comptes IPTV |
| Aperçu vidéo de la chaîne sur l'accueil | TiviMate | ⏳ refusé | élevé | ouvrirait un 2e flux (1 connexion seulement) |
| Rangées qui apparaissent en fondu au défilement | Disney+ | ⏳ | moyen | calques d'opacité pendant le défilement : risque de saccades sur une petite télé |

## Sélection à la télécommande

| Idée | Qui | MinouFlix | Coût | Remarque |
|---|---|---|---|---|
| Agrandissement de l'élément sélectionné | tous (Android TV : « scale ») | ✅ | faible | |
| Halo à la couleur de l'affiche | Apple TV (éclairage), Prime | ✅ Premium | faible | |
| Reflet de lumière qui traverse l'affiche | Apple TV (effet « lighting » de tvOS) | 🆕 télé | faible | un seul passage de 0,95 s, ne retarde aucune touche |
| Inclinaison 3D (parallaxe d'images en couches) | Apple TV | ⏳ | élevé | demande des images en couches (inexistantes en IPTV) et un suivi du pavé tactile |
| Sons de navigation | Apple TV, Android TV natif | ⏳ | faible | dépend du réglage « sons système » de la télé ; risque d'agacer, à décider avec Romain |
| Mémoire de la position dans chaque rangée | Netflix, Apple TV | ✅ | — | |

## Fiches

| Idée | Qui | MinouFlix | Coût | Remarque |
|---|---|---|---|---|
| Grand visuel plein écran, logo, résumé, boutons regroupés | Apple TV, Disney+, HBO Max | ✅ | — | |
| Apparition en cascade (titre, infos, résumé, boutons) | Apple TV, Disney+ | 🆕 télé | faible | structure fixe : le bouton sélectionné n'est jamais recréé |
| Image d'en-tête en profondeur au défilement | Apple TV (iPhone), Disney+ (téléphone) | 🆕 téléphone (fiche et accueil) | faible | simple déplacement d'un calque |
| L'affiche grandit jusqu'à la fiche | Apple TV, Netflix (téléphone) | ✅ (Standard et Premium) | — | |
| Casting, saga, titres proches | tous | ✅ | — | |
| Épisodes en cascade | Disney+ | ✅ Premium | faible | |

## Lecteur

| Idée | Qui | MinouFlix | Coût | Remarque |
|---|---|---|---|---|
| Écran de pause : titre (logo) et résumé sur l'image assombrie | Netflix (« Vous regardez »), Prime | 🆕 télé et téléphone | faible | après 6 s de pause commandes masquées ; décoratif, sans focus |
| Passer l'intro / le récap, épisode suivant avec compte à rebours | Netflix, Disney+, Prime | ✅ | — | |
| « Continuer à regarder ? » après plusieurs épisodes | Netflix | ✅ | — | |
| Heure de fin (« Se termine à 22:45 ») | Apple TV, Disney+, Prime | ⏳ | faible | c'est une information, pas un effet : à mettre dans tous les niveaux (hors du périmètre Premium) |
| Générique qui rétrécit dans un coin avant l'épisode suivant | Netflix, Disney+ | ⏳ | moyen | la vidéo ExoPlayer est une vue native (PlatformView) : la rétrécir est risqué à la télé |
| Vignettes d'aperçu sur la barre d'avancement | Netflix, Apple TV | ⏳ impossible | élevé | demanderait un 2e flux ou des vignettes du fournisseur (inexistantes en IPTV) |
| Commandes en verre (Liquid Glass) | Apple TV (tvOS 26) | ✅ iPhone · ⏳ télé | élevé | flou trop coûteux sur les puces graphiques de télé |
| Liste des chaînes / guide par-dessus le direct | TiviMate | ✅ (zapping, guide, épisodes en bas) | — | |
| Statistiques de lecture | TiviMate, Kodi | ✅ | — | |

## Chargement, typographie, retours

| Idée | Qui | MinouFlix | Coût | Remarque |
|---|---|---|---|---|
| Squelettes à la place des roues | Netflix, Disney+, HBO Max | ✅ · 🆕 reflet qui glisse en Premium (24/12) | faible | plus aucune reconstruction par image, à tous les niveaux |
| Fondu des images à l'arrivée | tous | ✅ | — | |
| Police d'affichage serrée sur les titres | Netflix Sans, SF Pro | ✅ Inter à approche resserrée | — | |
| Retour haptique au toucher | Apple TV (iPhone), Netflix | ✅ | — | |
| Grain de film / bruit | quelques applis | ⏳ refusé | — | Romain n'en veut pas |
| Profils avec avatars | Netflix, Disney+ | ✅ | — | |

## Ce qui reste à décider

- Heure de fin dans le lecteur : utile à tous les niveaux, donc pas une option Premium.
- Sons de navigation à la télé : seulement si Romain le souhaite.
- Générique rétréci : à tester sur une vraie télé avant d'y toucher (vue vidéo native).

## À faire (non commencé)

- Rangées en fondu au défilement, seulement si `Perf.hd` (mémoire suffisante).
- Vérifier sur une vraie télé : écran de pause, reflet sur l'affiche, fondu et lueur de l'accueil, cascade de la fiche (Premium sur 1,9 Go). Sur l'émulateur 1,9 Go, le Premium faisait tomber l'émulateur à l'accueil (flou de la barre d'onglets recalculé à chaque image) : corrigé le 25/12 (plus de flou à la télé), parcours Premium complet vérifié depuis.
