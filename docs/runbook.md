# Runbook

> État : CouchDB est déployé (#7), par `deploy/deploy.sh` (#8). Les sections « Déploiement » et « Redémarrage » sont écrites ; ailleurs, les grandes lignes viennent du cadrage. Chaque section se complète dans l'issue qui livre la partie correspondante.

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

Première installation :

1. Noter l'état de BetClash, pour vérifier à la fin qu'il n'a pas redémarré : `docker ps --format '{{.Names}} {{.Status}}'`.
2. Créer le dossier et le `.env`, une seule fois, sur le serveur. Le `.env` ne quitte jamais le serveur : `deploy.sh` ne le lit pas, ne le copie pas et ne l'affiche pas, il vérifie seulement qu'il existe et qu'il est en 600.

   ```sh
   sudo install -d -o debian -g debian /opt/obsidian-sync
   cd /opt/obsidian-sync
   install -m 600 /dev/null .env
   $EDITOR .env   # COUCHDB_USER, COUCHDB_PASSWORD (openssl rand -hex 24 : rien à échapper dans une URL ni dans le lien d'installation de LiveSync), COUCHDB_DATABASE ; modèle : .env.example
   ```

3. Depuis le Mac, à la racine du dépôt : `deploy/deploy.sh`. Voir « Mettre à jour » plus bas pour ce qu'il fait.
4. Vérifier, depuis le Mac :

   ```sh
   curl -u admin https://sync.olivier-petit.dev/            # mot de passe demandé ; {"couchdb":"Welcome",...}
   curl -s -o /dev/null -w '%{http_code}\n' https://sync.olivier-petit.dev/   # 401 : rien sans identifiants
   curl -si -X OPTIONS https://sync.olivier-petit.dev/ \
     -H 'Origin: app://obsidian.md' -H 'Access-Control-Request-Method: PUT' \
     -H 'Access-Control-Request-Headers: authorization, content-type'
     # 204, access-control-allow-origin: app://obsidian.md, access-control-allow-credentials: true
   curl -sI https://betclash.olivier-petit.dev/ | head -1     # BetClash répond toujours
   ```

   Puis sur le serveur : `ss -ltn | grep 5984` ne renvoie rien (aucun port ouvert sur l'hôte), et `docker ps --format '{{.Names}} {{.Status}}'` montre les conteneurs BetClash avec le même âge qu'à l'étape 1 de la première installation.

Retour arrière : `rm /opt/frankendeploy/caddy/apps/vault.caddy`, `docker exec caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile`, puis `docker compose down` dans `/opt/obsidian-sync`. Les volumes restent ; `docker compose down -v` les efface, données comprises.

À savoir :

- Changer `COUCHDB_PASSWORD` dans le `.env` ne change pas le mot de passe : l'image n'écrit l'administrateur qu'au premier démarrage, dans le volume `couchdb-config`. Changer d'abord le mot de passe dans CouchDB (`curl -u admin -X PUT https://sync.olivier-petit.dev/_node/_local/_config/admins/admin -d '"<nouveau>"'`), puis le `.env`, puis `docker compose up -d` ; sinon la sonde de santé échoue.
- Un réglage modifié par l'API de CouchDB (Fauxton, ou le bouton de correction de LiveSync) s'écrit dans le volume `couchdb-config` et l'emporte sur le fichier `livesync-ini` du Compose. Les réglages de référence restent ceux du Compose : vérifier avec `curl -u admin https://sync.olivier-petit.dev/_node/_local/_config/cors`.

### Mettre à jour

Depuis le Mac, à la racine du dépôt, sur la branche à déployer :

```sh
deploy/deploy.sh
```

Le script passe par `ssh betclash` (`DEPLOY_HOST` pour un autre hôte) et s'arrête à la première erreur. Sur le serveur, dans l'ordre :

1. Il refuse de continuer si `/opt/obsidian-sync/.env` manque ou n'est pas en 600.
2. Si `vault.caddy` a changé, il le valide dans le Caddy partagé **avant de rien toucher**. Un `vault.caddy` invalide posé dans `apps/` ferait échouer le prochain rechargement de Caddy, celui d'un déploiement de BetClash compris. La validation monte, dans le conteneur, une configuration de travail : les options globales du Caddyfile de frankendeploy, les autres sites de `apps/`, et le candidat à la place du `vault.caddy` en service. S'il est refusé, rien n'est modifié sur le serveur.
3. Il remplace `compose.yaml` s'il a changé, puis lance `docker compose pull` et `docker compose up -d`, et attend `couchdb-init`.
4. Si `vault.caddy` a changé, il le pose dans `/opt/frankendeploy/caddy/apps/` et recharge Caddy. Sinon, Caddy n'est pas rechargé.
5. Il affiche `docker compose ps`.

Rejouable : un second lancement sans changement ne recrée ni ne redémarre `couchdb`, et ne recharge pas Caddy (« inchangé » dans la sortie). Seul `couchdb-init`, arrêté par nature, se relance, constate que la base est là et s'arrête de nouveau.

Si le rechargement de Caddy échoue malgré la validation, le script remet l'ancien `vault.caddy` dans `apps/` (ou le retire s'il n'y en avait pas) : Caddy garde sa configuration en service, et le prochain rechargement, celui de BetClash compris, ne bute pas sur le nouveau fichier.

Montages du conteneur `caddy` de frankendeploy, relevés le 2026-11-20 et écrits dans `deploy/deploy-remote.sh` : `/opt/frankendeploy/caddy/Caddyfile` → `/etc/caddy/Caddyfile`, `apps/` → `/config/apps`, `logs/` → `/config/logs`. Avant de valider, le script vérifie que `/config/apps` existe dans le conteneur et que le Caddyfile contient la ligne `import /config/apps/*.caddy` ; sinon il s'arrête sans rien modifier. À reprendre si frankendeploy change ses montages ou son Caddyfile.

### Suite, à écrire dans les issues qui les livrent

1. Sur l'ordinateur, installer LiveSync, saisir l'URL et les identifiants, envoyer le vault. Sur le téléphone, installer LiveSync et récupérer la configuration par le lien d'installation qu'il génère.
2. Dans claude.ai, ajouter le connecteur personnalisé qui pointe sur l'URL du MCP, puis tester `relances_du_jour`.

### Tester en local

- `bash deploy/tests/integration.sh` monte `compose.yaml` avec un Caddy qui charge `vault.caddy` comme celui du serveur, avec des certificats locaux, puis vérifie en HTTPS la bannière, la base, les réglages de LiveSync, le CORS et la persistance. Il faut Docker, `curl`, `jq`, et le port `127.0.0.1:18443` libre (`TEST_HTTPS_PORT` pour en changer).
- `bash deploy/tests/deploy-script.sh` joue `deploy.sh` contre un hôte SSH de test (`deploy/tests/ssh-host`) qui pilote le Docker local, avec un Caddy monté comme celui du serveur et un faux site BetClash : refus sans `.env` en 600, premier déploiement, second déploiement sans changement, arrêt sur un `vault.caddy` invalide, aucune valeur du `.env` dans la sortie. Il faut Docker, `ssh`, `curl`, et les ports `127.0.0.1:2222` et `127.0.0.1:18445` libres. Il lance un projet Compose `obsidian-sync` sur le Docker local, retiré à la fin.

La CI les joue sur les PR vers `develop` et `main`.

## Redémarrage

Sur le serveur, dans `/opt/obsidian-sync`. Rien ici ne touche BetClash ni le Caddy partagé.

- Contrôler : `docker compose ps -a`, puis `docker compose logs --tail 50 couchdb`. `couchdb` doit être « healthy » ; `couchdb-init` « Exited (0) » est normal, il s'arrête une fois la base créée.
- Un seul service : `docker compose restart couchdb`. Les clients LiveSync reprennent seuls la réplication quand il revient.
- Toute la pile : `docker compose restart`.
- Après un changement du `.env` : `docker compose up -d`, qui recrée les conteneurs concernés (`restart` ne relit pas le `.env`). Pour le mot de passe de CouchDB, voir « À savoir » plus haut.
- Après un redémarrage du serveur : rien à faire, les conteneurs sont en `restart: unless-stopped`. Vérifier `docker compose ps`.
- Si `sync.olivier-petit.dev` répond 502 alors que `couchdb` est « healthy » : Caddy ne joint plus CouchDB par le réseau `frankendeploy`. Vérifier `docker network inspect frankendeploy --format '{{range .Containers}}{{.Name}} {{end}}'`, qui doit citer `caddy` et `obsidian-sync-couchdb-1`, puis `docker compose up -d`.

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
