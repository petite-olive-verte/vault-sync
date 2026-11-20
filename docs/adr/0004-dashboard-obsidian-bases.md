---
statut: Accepté
date: 2026-11-20
decideurs: Olivier
---

# Construire le tableau de bord avec Obsidian Bases

## Contexte et problème

Dans Notion, Olivier pilote sa prospection depuis un tableau de bord : relances à faire, pipeline par statut, prescripteurs, tâches de la semaine, indicateurs du lundi. Après la migration, chaque fiche du CRM devient une note dont les propriétés vivent dans le frontmatter. Il faut retrouver ces vues dans Obsidian, sur l'ordinateur comme sur l'iPhone.

## Facteurs de décision

- Marche sur téléphone.
- Pas de plugin tiers pour l'essentiel.
- Les vues vivent dans des fichiers versionnés, livrés par `vault-template/`.
- Elles lisent les propriétés telles que la migration les produit.

## Options envisagées

- Obsidian Bases, plugin intégré à Obsidian
- Dataview, plugin communautaire de requêtes

## Décision

Option retenue : « Obsidian Bases », parce que c'est un plugin intégré qui marche sur téléphone et que ses vues tiennent dans des fichiers `.base`.

- `CRM/CRM.base` porte les vues Relances à faire, Pipeline et Prescripteurs.
- `Tâches/Tâches.base` porte les vues Cette semaine, En retard, Lyve…
- `00 Tableau de bord.md`, ouverte au démarrage, intègre chaque vue, par exemple `![[CRM.base#Relances à faire]]`.

| Bloc du tableau de bord | Contenu | Remplace dans Notion |
| --- | --- | --- |
| Relances à faire | Contacts dont la relance est dépassée ou tombe aujourd'hui, hors « Perdu » et « En veille », triés par priorité | Vue Relances à faire |
| Pipeline | Contacts groupés par statut, avec prochaine action et date de relance | Vue Pipeline |
| Prescripteurs | Contacts de type Prescripteur, avec dernier échange | Vue Prescripteurs |
| Tâches pro de la semaine | Tâches « À faire » ou « En cours » dont l'échéance tombe dans les 7 jours, triées par date | Emploi / To do |
| Indicateurs du lundi | Nombre de contacts par statut, échanges des 7 derniers jours | KPI du Plan commercial express |

### Conséquences

- Bien : aucune dépendance à un plugin communautaire pour les vues principales.
- Mauvais : le Pipeline s'affiche en tableau groupé par statut, pas en colonnes. Des colonnes demanderaient un plugin communautaire de kanban pour Bases. On commence en tableau et on juge à l'usage.
- À vérifier : la syntaxe des fichiers `.base` sur la version d'Obsidian installée, et le calcul de « Dernier échange » et « Nb échanges » à partir des notes d'échange qui pointent vers le contact.

### Confirmation

Après la migration, les relances des deux prochaines semaines apparaissent dans « Relances à faire », et le nombre de contacts par statut est le même que dans Notion.

## Avantages et inconvénients des options

### Obsidian Bases

- Bien : intégré, marche sur téléphone, vues en tableau et en cartes.
- Bien : on modifie une propriété directement depuis la vue.
- Mauvais : plus récent que Dataview, et sans code arbitraire dans les requêtes.

### Dataview

- Bien : mûr, avec un langage de requête riche et du JavaScript possible.
- Mauvais : plugin communautaire, à installer et à suivre sur chaque appareil.
- Mauvais : résultats en lecture seule.

## Plus d'informations

- Esquisse de `CRM.base` dans le [plan détaillé](https://claude.ai/artifact/U5erbwwK3DnLqGFFNV6SnQ).
- Propriétés des fiches dans le [cadrage](../cadrage.md#structure-du-vault).
- À trancher au début de l'épique tableau de bord : dans Notion, la vue « Relances à faire » du tableau de bord garde « En veille » parmi les statuts actifs (inventaire du 2026-11-19), alors que le tableau ci-dessus l'exclut ; et Contacts a deux vues « Pipeline » et deux « Relances à faire » aux filtres différents.
