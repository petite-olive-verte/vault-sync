# vault-sync

This repository prepares the move from Notion to an Obsidian vault, synced between Olivier's computer and iPhone and hosted on the BetClash server. Claude reads and edits the vault through a remote MCP server, to keep the prospecting CRM and the tasks up to date. A dashboard built with Obsidian Bases replaces the Notion one, with follow-ups, the pipeline, referrers and the week's tasks.

## Status

Grill done (19 and 20 November 2026), nothing built yet. The decisions are in the [scoping document](docs/cadrage.md) and the [ADRs](docs/adr/README.md). The work is split into four epics, in this order: infrastructure and sync, Notion migration, MCP, dashboard. Nothing is installed on the BetClash server.

## Architecture

```
Computer   (Obsidian + LiveSync) ─┐
Phone      (Obsidian + LiveSync) ─┼─ HTTPS ─ Shared Caddy  ─┬─ CouchDB ⇄ LiveSync CLI (daemon) ⇄ Vault files (Markdown)
Claude (claude.ai, MCP connector) ┘   (frankendeploy)        └─ MCP server + OAuth ──────────────────────┘
                                                                Nightly backup (restic) → Infomaniak S3
```

The devices sync with CouchDB. The official LiveSync CLI keeps a copy of the vault as Markdown files up to date. The MCP server reads and writes these files for Claude, and the backup sends them every night, encrypted, to Infomaniak's S3 storage.

| Service | Role | Exposed to the internet |
| --- | --- | --- |
| `couchdb` | LiveSync sync database | Yes, `sync.olivier-petit.dev`, through the shared Caddy |
| `livesync-cli` | Copies CouchDB to the vault files, and the other way round | No |
| `vault-mcp` | MCP server and OAuth for Claude | Yes, `mcp.olivier-petit.dev`, through the shared Caddy |

HTTPS comes from the frankendeploy Caddy, already running on the server for BetClash.

The project uses only European services (European Union or Switzerland). Dependencies outside Europe are listed and accepted one by one in [ADR 0005](docs/adr/0005-hebergement-serveur-betclash.md#dépendances-hors-europe).

## Planned layout

```
deploy/           compose.yaml, vault.caddy, deploy.sh, backup scripts
mcp/              MCP server
migration/        scripts to import and clean up the Notion export
vault-template/   vault structure, note templates, .base files
docs/
  cadrage.md      goal, decisions, questions for the grill
  adr/            architecture decisions in MADR format
  runbook.md      deployment, restart, backups, restore, monitoring
```

## Documentation

- [Scoping document](docs/cadrage.md)
- [Architecture decisions](docs/adr/README.md)
- [Runbook](docs/runbook.md)
- [Contributing](CONTRIBUTING.md): branches, PRs, TDD, Conventional Commits
- [Detailed plan](https://claude.ai/artifact/U5erbwwK3DnLqGFFNV6SnQ): comparison of sync options, draft of `CRM.base`, schedule
