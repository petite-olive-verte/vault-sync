# vault-sync

Ce dépôt prépare le remplacement de Notion par un vault Obsidian, synchronisé entre l'ordinateur et l'iPhone d'Olivier et hébergé sur le serveur BetClash. Claude lit et modifie le vault par un serveur MCP distant, pour tenir le CRM de prospection et les tâches. Un tableau de bord en Obsidian Bases remplace celui de Notion avec les relances, le pipeline, les prescripteurs et les tâches de la semaine.

## État

Cadrage, rien de développé. Le grill de conception tranche les questions ouvertes du [cadrage](docs/cadrage.md#questions-pour-le-grill), puis le travail part en épiques et issues dans le Project GitHub « Migration Notion → Obsidian ». Rien n'est installé sur le serveur BetClash.

## Architecture

```
Ordinateur (Obsidian + LiveSync) ─┐
Téléphone  (Obsidian + LiveSync) ─┼─ HTTPS ─ Caddy ─┬─ CouchDB ⇄ Pont LiveSync ⇄ Fichiers du vault (Markdown)
Claude (claude.ai, connecteur MCP)┘                 └─ Serveur MCP ───────────────────┘
                                                        Sauvegarde nuit → stockage objet UE
```

Les appareils synchronisent avec CouchDB. Le pont LiveSync tient à jour une copie du vault en fichiers Markdown. Le serveur MCP lit et écrit ces fichiers pour Claude, et la sauvegarde les envoie chaque nuit vers un stockage objet en Europe.

| Service | Rôle | Exposé sur Internet |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, en HTTPS via Caddy |
| `livesync-bridge` | Recopie CouchDB vers les fichiers du vault, et inversement | Non |
| `vault-mcp` | Serveur MCP pour Claude | Oui, en HTTPS via Caddy, authentifié |
| `caddy` | Certificats et HTTPS automatiques | Ports 80 et 443 |

Le projet n'utilise que des services européens. Les dépendances hors UE sont listées et assumées une par une dans l'[ADR 0005](docs/adr/0005-hebergement-serveur-betclash.md#dépendances-hors-ue).

## Arborescence prévue

```
deploy/           compose.yaml, Caddyfile, scripts de sauvegarde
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
