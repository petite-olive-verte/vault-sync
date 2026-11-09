---
statut: Proposé
date: 2026-11-06
decideurs: Olivier
---

# Donner accès à Claude par un serveur MCP maison sur les fichiers du vault

## Contexte et problème

Claude travaille depuis claude.ai, dans le cloud. Pour lire et modifier le vault, il lui faut un serveur MCP joignable en HTTPS depuis Internet, protégé par une authentification et branché comme connecteur personnalisé. Ce serveur écrit dans le CRM : une erreur peut écraser une fiche contact.

## Facteurs de décision

- Marche sans ordinateur allumé, en lisant les fichiers que produit le pont de l'[ADR 0002](0002-pont-livesync-fichiers-serveur.md).
- Des outils taillés pour l'usage : relances, échanges, tâches, propriétés du frontmatter.
- Olivier maîtrise tout le code qui écrit dans le vault.
- Une authentification que les connecteurs personnalisés de claude.ai acceptent, sans service hors UE.

## Options envisagées

- MCP maison qui lit et écrit les fichiers Markdown du vault
- MCP générique sur fichiers, open source, en stdio, exposé en HTTP par un adaptateur
- MCP Obsidian qui passe par le plugin Local REST API

## Décision

Option proposée : « MCP maison sur les fichiers ». Il tient en une centaine de lignes, ses outils parlent de contacts et de relances, et aucun code tiers n'écrit dans le vault.

Reste à trancher au grill :

- le langage, PHP avec le SDK MCP de Symfony ou TypeScript avec le SDK officiel ;
- le transport, Streamable HTTP a priori ;
- l'authentification exigée à date par les connecteurs personnalisés de claude.ai, OAuth avec enregistrement dynamique des clients ou autre, et comment l'implémenter sans service hors UE.

### Outils envisagés

| Outil | Rôle |
| --- | --- |
| `rechercher` | Plein texte et filtre par propriété : statut, type, tag |
| `lire_note` | Contenu et propriétés d'une note |
| `ecrire_note` | Crée ou remplace une note, uniquement dans le vault |
| `modifier_proprietes` | Modifie le frontmatter sans toucher au texte |
| `ajouter_echange` | Crée une note d'échange liée à un contact et repousse sa relance à J+7 |
| `relances_du_jour` | Contacts dont la relance est dépassée |
| `ajouter_tache` | Crée une tâche avec statut, échéance, priorité et tags |

### Règles

- Le MCP ne supprime aucun fichier.
- L'accès reste confiné au dossier du vault : aucun chemin en `..`, aucun lien symbolique qui sort du dossier.
- Chaque écriture laisse une ligne dans un journal.
- Le MCP écrit dans les fichiers. Le pont renvoie ces écritures dans CouchDB, puis vers les appareils.

### Conséquences

- Bien : chaque ligne qui écrit dans le CRM est relue et testée.
- Bien : `ajouter_echange` applique la relance à J+7 comme le modèle de note Échange.
- Mauvais : du code à maintenir, et une authentification à implémenter.
- Mauvais : ce que Claude lit part chez Anthropic, aux États-Unis. C'est le but du projet. La dépendance figure dans l'[ADR 0005](0005-hebergement-serveur-betclash.md#dépendances-hors-ue).

### Confirmation

Les tests unitaires couvrent chaque outil et chaque règle de confinement. Depuis claude.ai, `relances_du_jour` renvoie les mêmes contacts que la vue « Relances à faire » du tableau de bord.

## Avantages et inconvénients des options

### MCP maison sur les fichiers

- Bien : outils sur mesure, code maîtrisé.
- Mauvais : à écrire, tester et maintenir.

### MCP générique derrière un adaptateur HTTP

- Bien : plus rapide à brancher.
- Mauvais : des outils génériques, lire, écrire, lister, sans notion de contact ni de relance.
- Mauvais : deux briques tierces entre Claude et le CRM.

### MCP Obsidian via Local REST API

- Bien : c'est le fonctionnement des serveurs MCP Obsidian les plus connus.
- Mauvais : il exige Obsidian ouvert sur un ordinateur. Quand l'ordinateur dort, Claude n'a plus accès au vault.

## Plus d'informations

- Dépend de l'[ADR 0002](0002-pont-livesync-fichiers-serveur.md).
- Questions du grill : langage, authentification, stratégie de tests, unitaires sur les outils, intégration avec un vault de test, e2e avec le connecteur claude.ai.
