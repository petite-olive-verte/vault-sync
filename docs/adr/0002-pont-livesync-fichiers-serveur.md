---
statut: Proposé
date: 2026-11-06
decideurs: Olivier
---

# Matérialiser le vault en fichiers sur le serveur avec le pont LiveSync

## Contexte et problème

LiveSync range le vault dans CouchDB sous forme de documents découpés en morceaux, chiffrés si le chiffrement de bout en bout est activé. Le serveur MCP et la sauvegarde ont besoin de fichiers Markdown ordinaires sur le serveur. Une écriture de Claude doit aussi revenir sur l'ordinateur et l'iPhone en quelques secondes.

## Facteurs de décision

- Le MCP lit et écrit des fichiers Markdown sans connaître le format de LiveSync.
- La propagation marche dans les deux sens, des appareils vers les fichiers et des fichiers vers les appareils.
- Le chiffrement de bout en bout de LiveSync reste activé.
- Quand Claude et Olivier modifient la même note, rien ne se perd.

## Options envisagées

- Pont LiveSync, `livesync-bridge`, qui recopie CouchDB vers un dossier de fichiers et inversement
- Serveur MCP qui lit et écrit directement dans CouchDB, au format de LiveSync
- Obsidian ouvert en permanence, avec le plugin Local REST API

## Décision

Option proposée : « Pont LiveSync », parce que le MCP et la sauvegarde travaillent alors sur de simples fichiers, et que le pont renvoie leurs écritures dans CouchDB.

### Conséquences

- Bien : le MCP ne dépend pas du format interne de LiveSync.
- Bien : la sauvegarde la plus simple à relire est une archive de fichiers Markdown.
- Mauvais : un conteneur de plus à exploiter et à surveiller.
- Mauvais : le pont doit connaître la phrase de passe du chiffrement. Elle vit dans un fichier de secrets que seul le pont peut lire.
- À vérifier au grill : la maturité du pont, son délai de propagation, et son comportement quand deux écritures touchent la même note.

### Confirmation

Sur un vault de test, une note créée sur l'ordinateur apparaît dans le dossier du serveur. Une note écrite dans ce dossier apparaît sur l'iPhone. Deux modifications concurrentes de la même note sont toutes les deux conservées.

## Avantages et inconvénients des options

### Pont LiveSync

- Bien : des fichiers ordinaires, lisibles par n'importe quel outil.
- Bien : synchro dans les deux sens.
- Mauvais : projet tiers dont la maturité reste à évaluer.

### MCP directement sur CouchDB

- Bien : un service de moins.
- Mauvais : le MCP doit réimplémenter le découpage et le chiffrement de LiveSync, et casse si ce format change.
- Mauvais : la sauvegarde n'a plus de fichiers à archiver.

### Obsidian ouvert en permanence avec Local REST API

- Bien : passe par l'application, sans format à connaître.
- Mauvais : il faut une instance d'Obsidian toujours ouverte. Sur le serveur, cela veut dire faire tourner l'application de bureau dans un conteneur avec un écran virtuel.

## Plus d'informations

- Dépend de l'[ADR 0001](0001-synchro-livesync-couchdb.md).
- Question du grill : maturité du pont, conflits entre Claude et Olivier, phrase de passe côté pont.
