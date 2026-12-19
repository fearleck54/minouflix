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
