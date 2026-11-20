# vault-sync

Ce dépôt prépare le remplacement de Notion par un vault Obsidian, synchronisé entre l'ordinateur et l'iPhone d'Olivier et hébergé sur le serveur BetClash. Claude lit et modifie le vault par un serveur MCP distant, pour tenir le CRM de prospection et les tâches. Un tableau de bord en Obsidian Bases remplace celui de Notion avec les relances, le pipeline, les prescripteurs et les tâches de la semaine.

## État

Grill fait (19 et 20 novembre 2026), rien de développé. Les décisions sont dans le [cadrage](docs/cadrage.md) et les [ADR](docs/adr/README.md) ; le travail part en quatre épiques, dans l'ordre : infrastructure et synchro, migration Notion, MCP, tableau de bord. Rien n'est installé sur le serveur BetClash.

## Architecture

```
Ordinateur (Obsidian + LiveSync) ─┐
Téléphone  (Obsidian + LiveSync) ─┼─ HTTPS ─ Caddy partagé ─┬─ CouchDB ⇄ CLI LiveSync (daemon) ⇄ Fichiers du vault (Markdown)
Claude (claude.ai, connecteur MCP)┘   (frankendeploy)        └─ Serveur MCP + OAuth ─────────────────────┘
                                                                Sauvegarde nuit (restic) → S3 Infomaniak
```

Les appareils synchronisent avec CouchDB. La CLI officielle de LiveSync tient à jour une copie du vault en fichiers Markdown. Le serveur MCP lit et écrit ces fichiers pour Claude, et la sauvegarde les envoie chaque nuit, chiffrés, vers le stockage S3 d'Infomaniak.

| Service | Rôle | Exposé sur Internet |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, `sync.olivier-petit.dev`, via le Caddy partagé |
| `livesync-cli` | Recopie CouchDB vers les fichiers du vault, et inversement | Non |
| `vault-mcp` | Serveur MCP et OAuth pour Claude | Oui, `mcp.olivier-petit.dev`, via le Caddy partagé |

Le HTTPS vient du Caddy de frankendeploy, déjà en place sur le serveur pour BetClash.

Le projet n'utilise que des services européens (Union européenne ou Suisse). Les dépendances hors Europe sont listées et assumées une par une dans l'[ADR 0005](docs/adr/0005-hebergement-serveur-betclash.md#dépendances-hors-europe).

## Arborescence prévue

```
deploy/           compose.yaml, vault.caddy, deploy.sh, scripts de sauvegarde
mcp/              serveur MCP
migration/        scripts d'import et de nettoyage de l'export Notion
vault-template/   structure du vault, modèles de notes, fichiers .base
docs/
  cadrage.md      objectif, décisions, questions pour le grill
  adr/            décisions d'architecture au format MADR
  runbook.md      déploiement, redémarrage, sauvegardes, restauration, surveillance
```

## Documentation

- [Cadrage](docs/cadrage.md)
- [Décisions d'architecture](docs/adr/README.md)
- [Runbook](docs/runbook.md)
- [Contribuer](CONTRIBUTING.md) : branches, PR, TDD, Conventional Commits
- [Plan détaillé](https://claude.ai/artifact/U5erbwwK3DnLqGFFNV6SnQ) : comparatif des synchros, esquisse de `CRM.base`, planning
