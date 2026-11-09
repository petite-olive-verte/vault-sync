# Runbook

> État : à écrire. Rien n'est déployé. Les grandes lignes ci-dessous viennent du cadrage. Chaque section se complète dans l'épique qui livre la partie correspondante.

Tout tourne en Docker Compose dans `/opt/obsidian-sync` sur le serveur BetClash, séparé de BetClash pour qu'un redémarrage de l'un ne touche pas l'autre.

| Service | Rôle | Exposé sur Internet |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, en HTTPS via Caddy, mot de passe fort |
| `livesync-bridge` | Recopie CouchDB vers les fichiers du vault, et inversement | Non |
| `vault-mcp` | Serveur MCP pour Claude | Oui, en HTTPS via Caddy, authentifié |
| `caddy` | Certificats et HTTPS automatiques | Ports 80 et 443 |

## Déploiement

À écrire. Grandes lignes :

1. Créer les sous-domaines vers l'IP du serveur, par exemple `sync.olivier-petit.dev` et `mcp.olivier-petit.dev`, à trancher au grill.
2. Copier `compose.yaml`, `Caddyfile` et `.env` dans `/opt/obsidian-sync`. Le `.env` contient le mot de passe CouchDB, la phrase de passe LiveSync et le secret d'authentification du MCP. Il passe en droits 600.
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
- Une copie hors du serveur, en Europe, sur un stockage objet Scaleway ou OVHcloud. L'outil de sauvegarde la chiffre, restic par exemple. 90 jours gardés.
- Chaque appareil synchronisé garde en plus une copie complète du vault.

## Restauration

À écrire. Grandes lignes :

- Arrêter le pont, remettre les fichiers du vault depuis l'archive, relancer le pont, qui renvoie tout dans CouchDB.
- Si CouchDB est perdue, la recréer vide et laisser l'ordinateur la remplir.
- Jouer une restauration complète une fois après la mise en place, puis une fois par trimestre.

## Surveillance

À écrire. Grandes lignes :

- Une sonde de disponibilité sur les deux URL, avec un outil européen ou la surveillance BetClash existante.
- Une alerte si le disque dépasse 80 %.
