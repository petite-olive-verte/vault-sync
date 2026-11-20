# Runbook

> État : à écrire. Rien n'est déployé. Les grandes lignes ci-dessous viennent du cadrage. Chaque section se complète dans l'épique qui livre la partie correspondante.

Tout tourne en Docker Compose dans `/opt/obsidian-sync` sur le serveur BetClash, séparé de BetClash pour qu'un redémarrage de l'un ne touche pas l'autre.

| Service | Rôle | Exposé sur Internet |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, `sync.olivier-petit.dev`, via le Caddy partagé, mot de passe fort |
| `livesync-cli` | Recopie CouchDB vers les fichiers du vault, et inversement | Non |
| `vault-mcp` | Serveur MCP et OAuth pour Claude | Oui, `mcp.olivier-petit.dev`, via le Caddy partagé |

Le HTTPS vient du Caddy de frankendeploy (`/opt/frankendeploy/caddy/apps/vault.caddy`), partagé avec BetClash.

## Déploiement

À écrire. Grandes lignes :

1. Créer chez Cloudflare `sync.olivier-petit.dev` et `mcp.olivier-petit.dev` vers l'IP du serveur, en DNS seul (sans proxy).
2. Depuis le Mac, `deploy/deploy.sh` copie `compose.yaml` dans `/opt/obsidian-sync` et `vault.caddy` dans le Caddy partagé, puis recharge Caddy après validation. Le `.env` (mot de passe CouchDB, phrase de passe LiveSync, hachage du mot de passe de connexion du MCP) se crée une fois sur le serveur, en droits 600, et ne quitte jamais le serveur.
3. Lancer `docker compose up -d`, puis initialiser CouchDB : administrateur, base, réglages CORS demandés par LiveSync.
4. Sur l'ordinateur, installer LiveSync, saisir l'URL et les identifiants, envoyer le vault. Sur le téléphone, installer LiveSync et récupérer la configuration par le lien d'installation qu'il génère.
5. Dans claude.ai, ajouter le connecteur personnalisé qui pointe sur l'URL du MCP, puis tester `relances_du_jour`.

## Redémarrage

À écrire. Grandes lignes :

- Tout redémarrer : `cd /opt/obsidian-sync && docker compose restart`.
- Un seul service : `docker compose restart vault-mcp`.
- Contrôler : `docker compose ps`, puis `docker compose logs --tail 50 <service>`.
- Les conteneurs sont en `restart: unless-stopped` et repartent seuls après un redémarrage du serveur.

## Sauvegardes

À écrire. Grandes lignes :

- Chaque nuit, une archive des fichiers du vault et une sauvegarde de CouchDB, 14 jours gardés sur le serveur.
- Une copie hors du serveur, sur le stockage S3 d'Infomaniak, chiffrée par restic. 90 jours gardés.
- Une sonde healthchecks.io attend le signal de la sauvegarde de nuit, et envoie un e-mail s'il manque.
- Chaque appareil synchronisé garde en plus une copie complète du vault.

## Restauration

À écrire. Grandes lignes :

- Arrêter la CLI LiveSync, remettre les fichiers du vault depuis la sauvegarde, relancer la CLI, qui renvoie tout dans CouchDB.
- Si CouchDB est perdue, la recréer vide et laisser l'ordinateur la remplir.
- Jouer une restauration complète une fois après la mise en place, puis une fois par trimestre.

## Surveillance

À écrire. Grandes lignes :

- Une sonde de synchro healthchecks.io : un fichier témoin écrit toutes les 15 minutes dans un dossier exclu de la synchro vers les appareils doit arriver dans CouchDB, sinon un e-mail part.
- Une sonde de disponibilité sur les deux URL.
- Une alerte si le disque dépasse 80 %.
