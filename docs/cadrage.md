# Cadrage : Obsidian auto-hébergé avec accès Claude (MCP)

> Projet perso d'Olivier, lancé le 9 novembre 2026. Remplace Notion. Plan détaillé (architecture, comparatif, runbook) : https://claude.ai/artifact/U5erbwwK3DnLqGFFNV6SnQ

## Objectif

Remplacer Notion par un vault Obsidian synchronisé sur tous les appareils d'Olivier (ordinateur, iPhone), hébergé sur son petit serveur BetClash (quelques Go), et lisible / modifiable par Claude via un serveur MCP distant. Retrouver dans Obsidian le CRM de prospection et un tableau de bord équivalent à celui de Notion.

## Décisions déjà prises

| Sujet | Décision | Date |
| --- | --- | --- |
| Synchronisation | Self-hosted LiveSync (plugin Obsidian) + CouchDB sur le serveur BetClash | 06/11/2026 |
| Fichiers côté serveur | CLI officielle de LiveSync en mode `daemon`, version épinglée, qui matérialise le vault en Markdown sur le serveur, dans les deux sens ([ADR 0002](adr/0002-pont-livesync-fichiers-serveur.md)) | 20/11/2026 |
| Accès Claude | MCP maison en TypeScript sur les fichiers du vault, `mcp.olivier-petit.dev`, OAuth par `oidc-provider` (un seul client, mot de passe d'Olivier), filtre IP d'Anthropic sur `/mcp` et `/token` ([ADR 0003](adr/0003-mcp-maison-sur-fichiers.md)) | 20/11/2026 |
| Dashboard | Obsidian Bases (plugin intégré) : `CRM.base`, `Tâches.base`, note `00 Tableau de bord.md` ([ADR 0004](adr/0004-dashboard-obsidian-bases.md)) | 20/11/2026 |
| Notion | Gardé en lecture seule un mois, rien supprimé | 06/11/2026 |
| Hébergement | Serveur BetClash (Infomaniak, Genève), Docker Compose dans `/opt/obsidian-sync`, Caddy partagé de frankendeploy, `sync.` et `mcp.olivier-petit.dev` en DNS seul ; déploiement depuis le Mac par SSH ; sauvegardes restic vers le S3 d'Infomaniak ; sondes healthchecks.io ([ADR 0005](adr/0005-hebergement-serveur-betclash.md)) | 20/11/2026 |
| Tests | Unitaires vitest ; intégration sur une pile Compose de test (CouchDB + CLI) ; e2e : test automatique du parcours OAuth et liste de contrôle manuelle depuis claude.ai | 20/11/2026 |

Contraintes permanentes : services européens uniquement, Union européenne ou Suisse (signaler toute dépendance hors Europe), TDD (rouge puis vert), runbook (déploiement, redémarrage, sauvegardes), ADR pour chaque décision structurante.

## Architecture cible

```
Ordinateur (Obsidian + LiveSync) ─┐
Téléphone  (Obsidian + LiveSync) ─┼─ HTTPS ─ Caddy partagé ─┬─ CouchDB ⇄ CLI LiveSync (daemon) ⇄ Fichiers du vault (Markdown)
Claude (claude.ai, connecteur MCP)┘   (frankendeploy)        └─ Serveur MCP + OAuth ─────────────────────┘
                                                                Sauvegarde nuit (restic) → S3 Infomaniak
```

| Service | Rôle | Exposé |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, `sync.olivier-petit.dev`, via le Caddy partagé |
| `livesync-cli` | CouchDB ⇄ fichiers du vault (mode `daemon`) | Non |
| `vault-mcp` | Serveur MCP et serveur d'autorisation OAuth pour Claude | Oui, `mcp.olivier-petit.dev`, via le Caddy partagé |

Le HTTPS vient du Caddy de frankendeploy déjà en place sur le serveur (`/opt/frankendeploy/caddy/apps/vault.caddy`).

## Serveur MCP : outils envisagés

| Outil | Rôle |
| --- | --- |
| `rechercher` | Plein texte + filtre par propriété (statut, type, tag) |
| `lire_note` | Contenu + propriétés d'une note |
| `ecrire_note` | Crée ou remplace une note, uniquement dans le vault |
| `modifier_proprietes` | Modifie le frontmatter sans toucher au texte |
| `ajouter_echange` | Crée une note d'échange liée à un contact et repousse sa relance à J+7 |
| `relances_du_jour` | Contacts dont la relance est dépassée |
| `ajouter_tache` | Crée une tâche (note) avec statut, échéance, priorité, tags |

Règles : pas de suppression de fichier, accès confiné au dossier du vault (pas de `..`, pas de liens symboliques sortants), journal de chaque écriture.

## Structure du vault

```
Vault/
  00 Tableau de bord.md
  CRM/
    Contacts/      une note par personne
    Entreprises/   une note par société
    Échanges/      une note par appel, rendez-vous ou message
    CRM.base       vues Relances à faire, Pipeline, Prescripteurs
  Tâches/
    Pro/           une note par tâche (ex-Emploi / To do)
    Perso/         une note par tâche (ex-Personnel / To do)
    Tâches.base    vues Cette semaine, En retard, Lyve…
  Stratégie/
  Projets/
  Modèles/
  Pièces jointes/
```

Fiche contact (propriétés reprises du Notion « Contacts », en minuscules sans accents) :

```yaml
type_fiche: contact
statut: En discussion        # À qualifier, À contacter, Contacté, En discussion, Diagnostic fait, Proposition envoyée, Cadrage signé, Client actif, En veille, Perdu
types: [Prescripteur, Agence]
tags: [lyve-in]
priorite: Haute
source: Recommandation
signal: [Démo à industrialiser]
entreprise: "[[Cosalys]]"
introduit_par: "[[Thibaut Jaillon]]"
relance: 2026-11-13
prochaine_action: Appeler mercredi après-midi
email:
telephone:
linkedin:
ville: Lyon
```

Échange : `contact`, `date`, `canal`. Tâche : `statut` (À faire / En cours / Fait), `echeance`, `priorite` (P0-P2), `tags`.

## Migration Notion

1. Inventaire : Emploi / CRM (Contacts, Échanges, Entreprises), Prospection mode d'emploi, Plan commercial express, Emploi / To do, Personnel / To do, Emploi / Projets.
2. Export : plugin officiel Importer (API Notion ou export HTML .zip, garder le .zip).
3. Nettoyage scripté : renommage des propriétés, relations → `[[liens]]`, retrait des identifiants Notion des noms de fichiers, rangement.
4. Contrôle : mêmes comptes que Notion, 10 fiches comparées champ par champ, relances à 2 semaines visibles dans le dashboard.
5. Bascule : Notion en lecture seule un mois.

## Grill (19 et 20 novembre 2026)

Les questions du cadrage sont tranchées : voir le tableau des décisions ci-dessus et les ADR 0002 à 0005. Workflow : celui d'abcrows, sans board ni mutation (voir [Contribuer](../CONTRIBUTING.md)).

## Épiques

Dans l'ordre :

1. `epic:infra-synchro` : CouchDB en ligne, déploiement, Mac et iPhone synchronisés, fichiers sur le serveur, sauvegardes, sonde de synchro.
2. `epic:migration-notion` : inventaire fait le 2026-11-19 (295 entrées dans les bases citées plus haut : Contacts 30, Échanges 13, Entreprises 9, To do Emploi 119, To do Personnel 124). Périmètre et nettoyage à trancher au début de l'épique.
3. `epic:mcp` : serveur MCP, OAuth, outils.
4. `epic:tableau-de-bord` : `CRM.base`, `Tâches.base`, `00 Tableau de bord.md`.

Seules les issues de la première épique sont écrites. Les suivantes se découpent au moment de les commencer.
