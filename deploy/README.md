Déploiement sur le serveur BetClash, à jouer selon le [runbook](../docs/runbook.md) :

- `compose.yaml` : la pile de `/opt/obsidian-sync` (CouchDB pour l'instant), sans port publié, sur le réseau `frankendeploy` du Caddy partagé.
- `vault.caddy` : le site `sync.olivier-petit.dev` pour ce Caddy, posé dans `/opt/frankendeploy/caddy/apps/`.
- `tests/` : le test d'intégration, `bash deploy/tests/integration.sh`.
