# Runbook

> État : rien n'est déployé. La section « Déploiement » de CouchDB est écrite (#7) ; ailleurs, les grandes lignes viennent du cadrage. Chaque section se complète dans l'issue qui livre la partie correspondante.

Tout tourne en Docker Compose dans `/opt/obsidian-sync` sur le serveur BetClash, séparé de BetClash pour qu'un redémarrage de l'un ne touche pas l'autre.

| Service | Rôle | Exposé sur Internet |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, `sync.olivier-petit.dev`, via le Caddy partagé, mot de passe fort |
| `livesync-cli` | Recopie CouchDB vers les fichiers du vault, et inversement | Non |
| `vault-mcp` | Serveur MCP et OAuth pour Claude | Oui, `mcp.olivier-petit.dev`, via le Caddy partagé |

Le HTTPS vient du Caddy de frankendeploy (`/opt/frankendeploy/caddy/apps/vault.caddy`), partagé avec BetClash.

## Déploiement

### CouchDB

Ce que la pile met en place (`deploy/compose.yaml`) :

- `couchdb` : image `couchdb:3.5.3`, nœud unique, administrateur créé au premier démarrage depuis le `.env`. Les réglages de LiveSync (authentification obligatoire, CORS pour `app://obsidian.md`, `capacitor://localhost` et `http://localhost`, tailles de requête et de document) sont dans le fichier `livesync-ini` du Compose. Données dans le volume `obsidian-sync_couchdb-data`, administrateur, uuid du serveur et secret des sessions dans `obsidian-sync_couchdb-config`.
- `couchdb-init` : crée la base `COUCHDB_DATABASE`, puis s'arrête. Rejouable.
- Aucun port publié sur l'hôte. CouchDB rejoint le réseau Docker `frankendeploy`, celui du Caddy partagé, qui le joint sous le nom `couchdb:5984`.

Prérequis :

- Les enregistrements DNS `sync.olivier-petit.dev` et `mcp.olivier-petit.dev` → `179.237.126.206` chez Cloudflare, en **DNS seul** (nuage gris). Vérifier : `dig +short sync.olivier-petit.dev` renvoie l'IP.
- Sur le serveur, Docker Compose 2.23 ou plus (`docker compose version`), pour les `configs` en ligne du Compose.
- Le réseau `frankendeploy` existe et Caddy y est : `docker network inspect frankendeploy --format '{{range .Containers}}{{.Name}} {{end}}'` cite `caddy`.

Première installation, à la main tant que `deploy/deploy.sh` (#8) n'existe pas :

1. Noter l'état de BetClash, pour vérifier à la fin qu'il n'a pas redémarré : `docker ps --format '{{.Names}} {{.Status}}'`.
2. Créer le dossier et le `.env`, une seule fois :

   ```sh
   sudo install -d -o debian -g debian /opt/obsidian-sync
   cd /opt/obsidian-sync
   install -m 600 /dev/null .env
   $EDITOR .env   # COUCHDB_USER, COUCHDB_PASSWORD (openssl rand -base64 32), COUCHDB_DATABASE ; modèle : .env.example
   ```

3. Depuis le Mac : `scp deploy/compose.yaml betclash:/opt/obsidian-sync/` et `scp deploy/vault.caddy betclash:/tmp/vault.caddy` (hors de `apps/`, donc ignoré par Caddy).
4. Démarrer CouchDB et créer la base :

   ```sh
   cd /opt/obsidian-sync
   docker compose up -d
   docker compose wait couchdb-init   # « exited with status code 0 »
   docker compose ps                  # couchdb « healthy »
   ```

5. Valider le candidat **avant** de le poser dans `apps/`, puis recharger. Un `vault.caddy` invalide posé dans `apps/` ferait échouer le prochain rechargement de Caddy, celui d'un déploiement de BetClash compris. La validation monte, dans le conteneur, une configuration de travail : les options globales du Caddyfile de frankendeploy, les autres sites de `apps/`, et le candidat à la place de l'éventuel `vault.caddy` en service.

   Montages du conteneur `caddy` (relevés le 2026-11-20) : `/opt/frankendeploy/caddy/Caddyfile` → `/etc/caddy/Caddyfile`, `apps/` → `/config/apps`, `logs/` → `/config/logs`. Le reste de `/opt/frankendeploy/caddy/` n'est pas visible du conteneur, d'où le `docker cp`.

   ```sh
   docker cp /tmp/vault.caddy caddy:/tmp/vault.caddy.candidat \
   && docker exec caddy sh -c '
     { sed "/^import /d" /etc/caddy/Caddyfile
       for f in /config/apps/*.caddy; do [ "$f" = /config/apps/vault.caddy ] || echo "import $f"; done
       echo "import /tmp/vault.caddy.candidat"
     } > /tmp/validation.Caddyfile
     caddy validate --config /tmp/validation.Caddyfile --adapter caddyfile' \
   && cp /tmp/vault.caddy /opt/frankendeploy/caddy/apps/vault.caddy \
   && docker exec caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile
   ```

   Si la validation échoue, rien n'est posé ni rechargé : corriger `deploy/vault.caddy` et reprendre à l'étape 3. `/opt/frankendeploy/caddy/` appartient à `debian`, l'utilisateur SSH : pas besoin de `sudo`.

6. Vérifier, depuis le Mac :

   ```sh
   curl -u admin https://sync.olivier-petit.dev/            # mot de passe demandé ; {"couchdb":"Welcome",...}
   curl -s -o /dev/null -w '%{http_code}\n' https://sync.olivier-petit.dev/   # 401 : rien sans identifiants
   curl -si -X OPTIONS https://sync.olivier-petit.dev/ \
     -H 'Origin: app://obsidian.md' -H 'Access-Control-Request-Method: PUT' \
     -H 'Access-Control-Request-Headers: authorization, content-type'
     # 204, access-control-allow-origin: app://obsidian.md, access-control-allow-credentials: true
   curl -sI https://betclash.olivier-petit.dev/ | head -1     # BetClash répond toujours
   ```

   Puis sur le serveur : `ss -ltn | grep 5984` ne renvoie rien (aucun port ouvert sur l'hôte), et `docker ps --format '{{.Names}} {{.Status}}'` montre les conteneurs BetClash avec le même âge qu'à l'étape 1.

Retour arrière : `rm /opt/frankendeploy/caddy/apps/vault.caddy`, `docker exec caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile`, puis `docker compose down` dans `/opt/obsidian-sync`. Les volumes restent ; `docker compose down -v` les efface, données comprises.

À savoir :

- Changer `COUCHDB_PASSWORD` dans le `.env` ne change pas le mot de passe : l'image n'écrit l'administrateur qu'au premier démarrage, dans le volume `couchdb-config`. Changer d'abord le mot de passe dans CouchDB (`curl -u admin -X PUT https://sync.olivier-petit.dev/_node/_local/_config/admins/admin -d '"<nouveau>"'`), puis le `.env`, puis `docker compose up -d` ; sinon la sonde de santé échoue.
- Un réglage modifié par l'API de CouchDB (Fauxton, ou le bouton de correction de LiveSync) s'écrit dans le volume `couchdb-config` et l'emporte sur le fichier `livesync-ini` du Compose. Les réglages de référence restent ceux du Compose : vérifier avec `curl -u admin https://sync.olivier-petit.dev/_node/_local/_config/cors`.

### Suite, à écrire dans les issues qui les livrent

1. `deploy/deploy.sh` (#8) reprend les étapes 3 à 5 depuis le Mac.
2. Sur l'ordinateur, installer LiveSync, saisir l'URL et les identifiants, envoyer le vault. Sur le téléphone, installer LiveSync et récupérer la configuration par le lien d'installation qu'il génère.
3. Dans claude.ai, ajouter le connecteur personnalisé qui pointe sur l'URL du MCP, puis tester `relances_du_jour`.

### Tester la pile en local

`bash deploy/tests/integration.sh` monte `compose.yaml` avec un Caddy qui charge `vault.caddy` comme celui du serveur, avec des certificats locaux, puis vérifie en HTTPS la bannière, la base, les réglages de LiveSync, le CORS et la persistance. Il faut Docker, `curl`, `jq`, et le port `127.0.0.1:18443` libre (`TEST_HTTPS_PORT` pour en changer). La CI le joue sur les PR vers `develop` et `main`.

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
