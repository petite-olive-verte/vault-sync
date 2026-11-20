Déploiement sur le serveur BetClash, à jouer selon le [runbook](../docs/runbook.md) :

- `compose.yaml` : la pile de `/opt/obsidian-sync` (CouchDB pour l'instant), sans port publié, sur le réseau `frankendeploy` du Caddy partagé.
- `vault.caddy` : le site `sync.olivier-petit.dev` pour ce Caddy, posé dans `/opt/frankendeploy/caddy/apps/`.
- `deploy.sh` : met le serveur à jour depuis le Mac, par SSH ; `deploy-remote.sh` en est la partie serveur.
- `tests/` : `integration.sh` teste la pile, `deploy-script.sh` teste `deploy.sh` contre un hôte SSH de test.
