# Play Console : réponses prêtes à copier (MinouFlix, Android + Android TV)

Identifiant de l'appli : `fr.app.minouflix`. Catégorie : Lecteurs et éditeurs vidéo. Langue principale : français.

## Fiche
Textes : voir `docs/store_listing.md`. Politique de confidentialité : https://fearleck54.github.io/minouflix/PRIVACY
Adresse d'assistance : contact@fearleck.org

## Sécurité des données (formulaire « Data safety »)
Données collectées, toutes facultatives (le compte l'est) :
| Donnée | Collectée | Partagée | Pourquoi | Chiffrée en transit | Suppression |
|---|---|---|---|---|---|
| Adresse e-mail | Oui | Non | Compte et synchronisation | Oui | Dans l'appli (Réglages › Déconnexion et suppression › Supprimer mon compte) |
| Identifiants d'abonnement IPTV | Oui (chiffrés avec le mot de passe du compte, illisibles par le serveur) | Non | Synchronisation entre appareils | Oui | Avec le compte |
| Historique de lecture, favoris, réglages | Oui (si compte) | Non | Reprise et synchronisation | Oui | Avec le compte |
| Voix | Non collectée par MinouFlix (traitement par le service de reconnaissance du système, seulement si l'utilisateur appuie sur le micro) | Non | Recherche vocale | n/a | n/a |
| Journal de diagnostic | Local, envoyé seulement si l'utilisateur le décide | Non | Assistance | n/a | n/a |

Pas de publicité, pas de pistage, aucune donnée vendue. Les données du compte sont sur Supabase (UE ou États-Unis selon le projet : à vérifier dans Supabase).

## Contenu et public
- Classification : tous publics sauf indication du fournisseur ; l'appli ne fournit aucun contenu (lecteur). Mode enfant avec code.
- Public cible : 18 ans et plus (classification IARC obtenue : PEGI 18).
- Aucune publicité. Aucun achat dans l'appli.

## Autorisations
- Internet (lecture des flux, synchronisation).
- Micro (RECORD_AUDIO) : recherche vocale, uniquement à la demande.
- Trafic non chiffré (HTTP) autorisé : la plupart des serveurs IPTV des utilisateurs n'ont pas de HTTPS. À justifier ainsi : « L'utilisateur saisit lui-même l'adresse de son fournisseur ; MinouFlix ne contacte que cette adresse et des services publics en HTTPS (TMDB, Supabase). »

## Notes pour le relecteur
MinouFlix est un lecteur : il ne contient aucune chaîne, aucun film, aucune liste. L'utilisateur ajoute sa propre source (Xtream ou M3U). Compte de démonstration et source de test : à renseigner ici avant l'envoi (voir « À faire »).

## Android TV
- Déclaration leanback, bannière 320×180 incluse, navigation entièrement à la télécommande.
- Captures TV 1920×1080 : `docs/store/` (tv_1_accueil, tv_2_films, tv_3_series, tv_4_sport), sans nom de chaîne ni de fournisseur.

## À faire avant l'envoi
1. Compte de démonstration + source de test légale (flux libres de droits) pour le relecteur.
2. Captures téléphone (1080×1920) sans nom de chaîne.
3. Compte développeur Google Play : test fermé de 12 testeurs pendant 14 jours avant la production (comptes personnels récents).
4. Fichier `.aab` signé (clé de dépôt dans les secrets GitHub : PLAY_UPLOAD_KEYSTORE_B64, PLAY_UPLOAD_STORE_PASSWORD, PLAY_UPLOAD_KEY_ALIAS), compilé avec `[aab]` dans le message du commit.
