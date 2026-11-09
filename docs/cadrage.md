# Cadrage : Obsidian auto-hébergé avec accès Claude (MCP)

> Projet perso d'Olivier, lancé le 9 novembre 2026. Remplace Notion. Plan détaillé (architecture, comparatif, runbook) : https://claude.ai/artifact/U5erbwwK3DnLqGFFNV6SnQ

## Objectif

Remplacer Notion par un vault Obsidian synchronisé sur tous les appareils d'Olivier (ordinateur, iPhone), hébergé sur son petit serveur BetClash (quelques Go), et lisible / modifiable par Claude via un serveur MCP distant. Retrouver dans Obsidian le CRM de prospection et un tableau de bord équivalent à celui de Notion.

## Décisions déjà prises

| Sujet | Décision | Date |
| --- | --- | --- |
| Synchronisation | Self-hosted LiveSync (plugin Obsidian) + CouchDB sur le serveur BetClash | 06/11/2026 |
| Fichiers côté serveur | Pont LiveSync (livesync-bridge) qui matérialise le vault en Markdown sur le serveur, dans les deux sens | 06/11/2026 (proposé) |
| Accès Claude | MCP maison sur les fichiers du vault, en HTTPS derrière Caddy, authentifié, connecté à claude.ai comme connecteur personnalisé | 06/11/2026 (proposé) |
| Dashboard | Obsidian Bases (plugin intégré) : `CRM.base`, `Tâches.base`, note `00 Tableau de bord.md` | 06/11/2026 (proposé) |
| Notion | Gardé en lecture seule un mois, rien supprimé | 06/11/2026 |
| Hébergement | Serveur BetClash, Docker Compose dans `/opt/obsidian-sync`, isolé de BetClash ; sauvegardes hors serveur sur stockage objet Scaleway ou OVHcloud | 06/11/2026 (proposé) |

Contraintes permanentes : services européens uniquement (signaler toute dépendance hors UE), TDD (rouge puis vert), runbook (déploiement, redémarrage, sauvegardes), ADR pour chaque décision structurante.

## Architecture cible

```
Ordinateur (Obsidian + LiveSync) ─┐
Téléphone  (Obsidian + LiveSync) ─┼─ HTTPS ─ Caddy ─┬─ CouchDB ⇄ Pont LiveSync ⇄ Fichiers du vault (Markdown)
Claude (claude.ai, connecteur MCP)┘                 └─ Serveur MCP ───────────────────┘
                                                        Sauvegarde nuit → stockage objet UE
```

| Service | Rôle | Exposé |
| --- | --- | --- |
| `couchdb` | Base de synchro LiveSync | Oui, HTTPS via Caddy |
| `livesync-bridge` | CouchDB ⇄ fichiers du vault | Non |
| `vault-mcp` | Serveur MCP pour Claude | Oui, HTTPS via Caddy, authentifié |
| `caddy` | HTTPS automatique | 80 / 443 |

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

## Questions pour le grill

- Hébergeur, pays, RAM et disque libres du serveur BetClash ; cohabitation avec BetClash (réseau Docker, Caddy partagé ou non).
- Sous-domaines (`sync.` / `mcp.` sur olivier-petit.dev ?).
- Langage du MCP : PHP (SDK MCP Symfony) ou TypeScript (SDK officiel) ? Transport Streamable HTTP.
- Authentification exigée par les connecteurs personnalisés claude.ai à date (OAuth / DCR, ou autre) et comment l'implémenter sans service hors UE.
- Pont LiveSync : maturité, gestion des conflits quand Claude et Olivier écrivent la même note, chiffrement de bout en bout (phrase de passe côté pont).
- Script de migration : dans ce dépôt ou à part ? Langage ? Tests sur un export réel anonymisé ?
- Découpage en épiques et issues, ordre de livraison (infra + synchro d'abord, puis migration, puis MCP, puis dashboard).
- Stratégie de tests : unitaires sur les outils MCP, intégration avec un vault de test, e2e (connecteur claude.ai).
