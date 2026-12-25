# Tests de bout en bout sur émulateur Android TV (19/12/2026)

Banc d'essai : workflow `emulateur.yml` (émulateur x86, `scripts/e2e/tv_parcours.sh`). Builds testées : 369 à 380.

## Parcours vérifié
Langue → compte (continuer sans compte) → source (playlist M3U de démo, clavier à l'écran) → catégories → chargement → accueil → onglet Sport.

## Défauts trouvés et corrigés
| # | Défaut | Correction (build) |
|---|---|---|
| 1 | Source : aucun élément sélectionné à l'arrivée | curseur sur le premier champ (380) |
| 2 | Sélecteur Identifiants / Playlist M3U sans cadre visible | `TvSegmented` (380) |
| 3 | Noms de langues traduits (« French »), OK sur la langue déjà choisie sans effet | noms natifs ; le curseur passe sur Continuer (378) |
| 4 | Textes français en appli anglaise (cartes QR, étapes, lien de saisie) | traductions en/es/de/pt (372) |
| 5 | Playlist M3U : `.mov`, `.m4v`, `.webm`… classés en chaînes | reconnus comme films (380, test ajouté) |
| 6 | Écran catégories : onglets, « Charger », titres de groupes non traduits | traduits (379) |
| 7 | Mails : bouton coupé, lien long, tombent en spam | modèles revus (bouton sur 2 lignes, un seul lien) |
| 8 | Création de compte avec une adresse déjà confirmée : faux message « e-mail envoyé » | message « un compte existe déjà » (376) |
| 9 | Onglet Sport tronqué, minute du rugby figée à 1', écussons absents sur la grande tuile | corrigé (373) |
| 10 | Configuration télé : → ne menait pas aux choix ; ← ne revenait pas à Continuer | corrigé + tests automatiques (367-368) |

## Défauts restants (à traiter)
1. **Clavier à l'écran** : le chemin vers « OK » est long (4 ↓ puis 5 →). Prévoir un raccourci.
2. Écran des catégories : « Tout » ne coche que l'onglet courant (Direct), les films restent décochés.
3. Pré-sélection (« Suggestion ») qui arrive quelques secondes après l'ouverture de l'écran des catégories.
4. Accueil sans films ni séries si on ne coche que le Direct : rien d'autre que le Sport (à améliorer).
5. Lecture d'une chaîne, onglets Direct/Films/Séries et lancement d'un match : **non vus** (l'émulateur de GitHub plante parfois ; le parcours doit être rejoué).
6. DMARC du domaine fearleck.org absent (mails en indésirables chez Hotmail).
7. Le rétro reste saccadé (profil de performance à faire sur l'appareil).

## Banc d'essai (limites)
L'émulateur de GitHub s'arrête parfois sans raison : relancer. Captures vides = adb ne répond plus (voir `debug.txt` joint).


## Test grandeur nature avec un abonnement réel (20/12/2026, builds 385-386)
Abonnement Xtream de test : 39 648 chaînes (874 catégories), 248 775 films (450), 54 859 séries (261) ; 1 seule connexion autorisée.

Constats :
- **Connexion** : fonctionne, mais depuis l'émulateur de GitHub elle échoue parfois (« le serveur ne répond pas ») alors que le fournisseur répond depuis ailleurs : limite du banc d'essai (adresses de serveurs partagées), pas un défaut de l'appli. Le message d'erreur est clair et propose de vérifier qu'aucun autre appareil n'utilise l'abonnement.
- **Écran de chargement** : barre de progression et message HORS ÉCRAN sur les boîtiers 1080p en 960×540 dp (cause du « chargement pas visible » signalé par Romain) → corrigé en 385 (l'ensemble se réduit pour tenir), marges resserrées en 386.
- **Chargement** : environ 2 minutes au premier lancement (53 + 49 + 27 catégories pré-cochées, chargées une à une). Accueil complet ensuite (Top 10, Au cinéma, affiches, notes, badges 4K / Nouveau).
- **Direct** : catégories (TNT, Sport, Sport events, Cinéma & séries, Info, Kids…), chaînes avec logos, programme en cours et barre de progression : OK.
- **Non vu avec l'abonnement réel** : lecture d'une chaîne, films, séries, sport (connexion instable depuis le banc d'essai).
- Secrets de test supprimés du dépôt ; captures publiques supprimées après téléchargement ; une valeur d'identifiants est apparue brièvement dans un fichier de diagnostic (bogue du script, corrigé) : le mot de passe de l'abonnement doit être changé.

## Passe de finition « 5 étoiles » (24/12/2026, version 411, émulateur 1,9 Go en Premium, anglais)
Défauts trouvés et corrigés :
| # | Défaut | Correction |
|---|---|---|
| 1 | Écran du compte (télé) : aucun élément sélectionné à l'arrivée | curseur sur « Saisir à la main », puis sur l'e-mail |
| 2 | Bouton blanc sélectionné presque invisible (anneau noir sur fond sombre) | anneau blanc à l'extérieur |
| 3 | Petite playlist M3U (groupes sans langue) : films voulus non cochés, accueil entièrement vide | catégories du type voulu cochées (≤ 12 catégories, hors adultes) ; accueil « que du direct » : message + « Voir les chaînes » |
| 4 | Retour depuis les questions de configuration : formulaire de la source vide | source déjà validée reprise |
| 5 | ~190 textes restés en français (filtres, fonds, confidentialité, nouveautés Android, lecteur, sport, test de la source, erreurs du fournisseur) ; gabarits trop généraux (« Afficher 3 titles ») | traduits ; le gabarit le plus précis l'emporte |
| 6 | Nouveautés Android : bandes-annonces encore annoncées | retirées du texte |
| 7 | **Premium télé : l'émulateur s'arrêtait net à l'accueil** (déjà le cas avant cette passe, en Premium seulement) : flou d'arrière-plan de la barre d'onglets recalculé à chaque image sous le zoom lent du grand visuel | plus de flou à la télé (barre, fenêtres), comme le prévoyait `Perf.blur` ; parcours Premium complet ensuite (accueil, fiche, lecture, pause, retour, direct, recherche, réglages) |
| 8 | Bouton de lecture traduit « Playback » (nom) au lieu de « Play » | clé distincte `kPlay` |
| 9 | Fiche : classification « -TP » | « Tout public » |
| 10 | Direct : « Démarrage lent… » recouvrait les boutons « Chaîne + / - » | passe en haut quand les commandes sont affichées |
| 11 | Retour depuis un onglet : la sélection disparaissait | revient sur l'onglet d'accueil |

Banc d'essai : le parcours de premier lancement à jour est « langue (bas bas OK) → qualité (droite OK = Premium) → compte (bas OK) → source (bas droite OK bas OK, saisie, 4×bas 5×droite OK) → version (OK gauche OK) → goûts (OK droite droite OK gauche×3 OK) → catégories (4×haut OK) ».

## 412 (25/12, Premium télé, émulateur, source M3U de démo) — non publiée
- OK : teinte du fond de l'accueil, « Se termine à » (fiche et lecteur), écran « À voir ensuite » (flèches, haut depuis Fermer, OK ouvre la fiche, Retour).
- Corrigé en cours de test : liste vide sans affiche fournie ; sélection qui partait sur le lecteur.
- Non vérifié : mode cinéma (animations coupées sur l'émulateur), téléphone, onglets Films et Séries.
