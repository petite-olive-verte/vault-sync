# Décisions d'architecture

Chaque décision structurante du projet a son ADR, au format [MADR](https://adr.github.io/madr/) traduit en français.

## Index

| N° | Décision | Statut | Date |
| --- | --- | --- | --- |
| [0001](0001-synchro-livesync-couchdb.md) | Synchroniser le vault avec Self-hosted LiveSync et CouchDB | Accepté | 2026-11-06 |
| [0002](0002-pont-livesync-fichiers-serveur.md) | Matérialiser le vault en fichiers sur le serveur avec la CLI officielle de LiveSync | Accepté | 2026-11-20 |
| [0003](0003-mcp-maison-sur-fichiers.md) | Donner accès à Claude par un serveur MCP maison sur les fichiers du vault | Accepté | 2026-11-20 |
| [0004](0004-dashboard-obsidian-bases.md) | Construire le tableau de bord avec Obsidian Bases | Accepté | 2026-11-20 |
| [0005](0005-hebergement-serveur-betclash.md) | Héberger sur le serveur BetClash, en Docker Compose isolé | Accepté | 2026-11-20 |

## Statuts

- Proposé : la décision est rédigée, pas encore validée.
- Accepté : Olivier l'a validée, au grill ou en relisant la PR.
- Remplacé par NNNN : une décision plus récente la remplace. L'ancien ADR reste en place, avec un lien vers le nouveau.
- Abandonné : la décision n'est plus d'actualité.

Un ADR accepté ne se réécrit pas. Changer d'avis, c'est écrire un nouvel ADR qui remplace l'ancien.

## Ajouter un ADR

1. Copier le modèle ci-dessous dans `NNNN-titre-court.md`, avec le numéro suivant.
2. Le remplir, statut « Proposé ».
3. Ajouter sa ligne dans l'index.
4. Ouvrir une PR vers `develop` avec le label `adr`.

## Modèle

````markdown
---
statut: Proposé
date: AAAA-MM-JJ
decideurs: Olivier
---

# Problème résolu et solution retenue, en une ligne

## Contexte et problème

Deux ou trois phrases : la situation, la question à trancher.

## Facteurs de décision

- …

## Options envisagées

- …

## Décision

Option retenue : « … », parce que …

### Conséquences

- Bien : …
- Mauvais : …

### Confirmation

Comment on vérifie que la décision est appliquée et qu'elle tient.

## Avantages et inconvénients des options

### Option 1

- Bien : …
- Mauvais : …

## Plus d'informations

Liens, questions ouvertes, ADR liés.
````
