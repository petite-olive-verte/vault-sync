---
statut: Accepté
date: 2026-11-20
decideurs: Olivier
---

# Donner accès à Claude par un serveur MCP maison sur les fichiers du vault

## Contexte et problème

Claude travaille depuis claude.ai, dans le cloud. Pour lire et modifier le vault, il lui faut un serveur MCP joignable en HTTPS depuis Internet, protégé par une authentification et branché comme connecteur personnalisé. Ce serveur écrit dans le CRM : une erreur peut écraser une fiche contact.

## Facteurs de décision

- Marche sans ordinateur allumé, en lisant les fichiers que la CLI LiveSync tient à jour ([ADR 0002](0002-pont-livesync-fichiers-serveur.md)).
- Des outils taillés pour l'usage : relances, échanges, tâches, propriétés du frontmatter.
- Olivier maîtrise tout le code qui écrit dans le vault.
- Une authentification que les connecteurs personnalisés de claude.ai acceptent, sans service d'identité tiers.

## Options envisagées

- MCP maison qui lit et écrit les fichiers Markdown du vault
- MCP générique sur fichiers, open source, en stdio, exposé en HTTP par un adaptateur
- MCP Obsidian qui passe par le plugin Local REST API

## Décision

Option retenue : « MCP maison sur les fichiers ». Ses outils parlent de contacts et de relances, et aucun code tiers n'écrit dans le vault.

### Langage et transport

- TypeScript sur Node, avec le SDK MCP officiel (`@modelcontextprotocol/server` et `@modelcontextprotocol/express`, v2). Le serveur MCP y est un « resource server » : il vérifie les jetons avec `requireBearerAuth` et `expectedResource`, et publie ses métadonnées (RFC 9728).
- Transport Streamable HTTP, sur `https://mcp.olivier-petit.dev`, port 443 (claude.ai refuse les autres ports).

### Authentification

claude.ai accepte un client OAuth saisi à la main (« Use your own OAuth client », sans secret, donc client public). Le SDK v2 ne fournit plus de serveur d'autorisation : on l'ajoute au même service.

- Serveur d'autorisation construit avec la bibliothèque `oidc-provider`, open source et certifiée OpenID. C'est du code dans le service, pas un service tiers.
- Un seul client déclaré : claude.ai, retour `https://claude.ai/api/mcp/auth_callback`, PKCE S256, jetons liés à la ressource `https://mcp.olivier-petit.dev` (RFC 8707), jetons de renouvellement à rotation.
- La page de connexion demande le mot de passe d'Olivier, stocké haché (argon2) dans le `.env` du serveur.
- En plus, Caddy n'accepte `/mcp` et `/token` que depuis les plages d'Anthropic (`160.79.104.0/21`, `153.61.208.0/20`, [liste publiée](https://platform.claude.com/docs/en/api/ip-addresses)). La page de connexion reste ouverte, puisque le navigateur d'Olivier l'affiche. Ce filtre réduit le bruit et ne remplace pas l'OAuth : tous les utilisateurs de Claude partagent ces adresses.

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

La liste se fixe au début de l'épique MCP, après la migration.

### Règles

- Le MCP ne supprime aucun fichier.
- L'accès reste confiné au dossier du vault : aucun chemin en `..`, aucun lien symbolique qui sort du dossier.
- Chaque écriture laisse une ligne dans un journal.
- Le MCP écrit dans les fichiers. La CLI LiveSync renvoie ces écritures dans CouchDB, puis vers les appareils.

### Conséquences

- Bien : chaque ligne qui écrit dans le CRM est relue et testée.
- Bien : `ajouter_echange` applique la relance à J+7 comme le modèle de note Échange.
- Bien : `oidc-provider` porte les parties délicates de l'OAuth (PKCE, indicateurs de ressource, rotation des jetons).
- Mauvais : du code à maintenir, dont la configuration d'`oidc-provider` et la page de connexion.
- Mauvais : ce que Claude lit part chez Anthropic, aux États-Unis. C'est le but du projet. La dépendance figure dans l'[ADR 0005](0005-hebergement-serveur-betclash.md#dépendances-hors-europe).

### Confirmation

- Unitaires (vitest) : chaque outil et chaque règle de confinement, sur un vault temporaire.
- E2E automatique : un script joue le client claude.ai contre le service lancé en local, de la page de connexion jusqu'au renouvellement du jeton, en passant par PKCE, l'obtention du jeton et un appel à `/mcp`.
- E2E manuel : une liste de contrôle depuis claude.ai. `relances_du_jour` y renvoie les mêmes contacts que la vue « Relances à faire » du tableau de bord.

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
- Exigences de claude.ai : [authentification des connecteurs](https://claude.com/docs/connectors/building/authentication.md), [ajout d'un connecteur personnalisé](https://claude.com/docs/connectors/custom/add-unlisted.md).
- Options écrites à la main pour le serveur d'autorisation et en-têtes statiques (bêta réservée à certaines organisations) : écartées au grill du 2026-11-20.
