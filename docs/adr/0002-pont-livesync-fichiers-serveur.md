---
statut: Accepté
date: 2026-11-20
decideurs: Olivier
---

# Matérialiser le vault en fichiers sur le serveur avec la CLI officielle de LiveSync

## Contexte et problème

LiveSync range le vault dans CouchDB sous forme de documents découpés en morceaux, chiffrés quand le chiffrement de bout en bout est activé. Le serveur MCP et la sauvegarde ont besoin de fichiers Markdown ordinaires sur le serveur. Une écriture de Claude doit aussi revenir sur l'ordinateur et l'iPhone en quelques secondes.

## Facteurs de décision

- Le MCP lit et écrit des fichiers Markdown sans connaître le format de LiveSync.
- La propagation marche dans les deux sens, des appareils vers les fichiers et des fichiers vers les appareils.
- Le chiffrement de bout en bout de LiveSync reste activé.
- Quand Claude et Olivier modifient la même note, rien ne se perd.
- Un outil publié, versionné, qu'on peut épingler.

## Options envisagées

- CLI officielle de LiveSync en mode `daemon`
- Pont LiveSync, `livesync-bridge`
- Serveur MCP qui lit et écrit directement dans CouchDB, au format de LiveSync
- Obsidian ouvert en permanence, avec le plugin Local REST API

## Décision

Option retenue : « CLI officielle de LiveSync en mode `daemon` », parce qu'elle partage le cœur du plugin, garde les deux versions d'une note en conflit au lieu d'en écraser une, et sort en image Docker versionnée à chaque release.

- Image `ghcr.io/vrtmrz/livesync-cli`, version épinglée (`1.0.51-cli` au 2026-11-20), jamais `latest`. Une montée de version se fait après lecture du changelog.
- Le coffre vit en Markdown dans `/opt/obsidian-sync/vault`. La CLI suit le flux `_changes` de CouchDB vers le disque, et surveille le disque vers CouchDB.
- La phrase de passe du chiffrement vit dans le `.env` du serveur, en droits 600.

Le pont `livesync-bridge` prévu au départ est écarté au grill du 2026-11-20 : aucune version publiée, aucune gestion de conflit (la dernière écriture gagne), des arrêts silencieux signalés dans ses issues, pas d'image Docker.

### Conséquences

- Bien : le MCP ne dépend pas du format interne de LiveSync.
- Bien : une note modifiée en même temps sur l'iPhone et par Claude garde ses deux versions, et Obsidian montre le conflit.
- Bien : la sauvegarde la plus simple à relire est une archive de fichiers Markdown.
- Mauvais : un conteneur de plus à exploiter et à surveiller. Une sonde vérifie que la synchro tourne ([ADR 0005](0005-hebergement-serveur-betclash.md)).
- Mauvais : la CLI garde une réplique locale de la base, donc plus de disque.
- Mauvais : la CLI connaît la phrase de passe. Les notes existent en clair sur le serveur, ce que le MCP exige de toute façon.
- À régler à l'installation : la clé d'identifiants (« ID key ») des coffres chiffrés et la normalisation des chemins (NFC) doivent être celles du plugin.

### Confirmation

Le test d'intégration, sur une pile CouchDB et CLI de test, vérifie trois choses : un fichier écrit sur le disque arrive dans CouchDB, un document de CouchDB arrive sur le disque, et deux modifications concurrentes de la même note sont toutes les deux conservées. En production, une note créée sur l'iPhone apparaît dans `/opt/obsidian-sync/vault`, et inversement.

## Avantages et inconvénients des options

### CLI officielle de LiveSync en mode `daemon`

- Bien : même cœur que le plugin, conflits conservés, image officielle versionnée.
- Mauvais : récente, avec des bugs corrigés ces dernières semaines. On épingle la version et on la surveille.

### Pont LiveSync

- Bien : des fichiers ordinaires, synchro dans les deux sens.
- Mauvais : jamais publié, maintenu par à-coups, aucune gestion de conflit, image à construire soi-même.

### MCP directement sur CouchDB

- Bien : un service de moins.
- Mauvais : le MCP doit réimplémenter le découpage et le chiffrement de LiveSync, et casse si ce format change.
- Mauvais : la sauvegarde n'a plus de fichiers à archiver.

### Obsidian ouvert en permanence avec Local REST API

- Bien : passe par l'application, sans format à connaître.
- Mauvais : il faut une instance d'Obsidian toujours ouverte. Sur le serveur, cela veut dire faire tourner l'application de bureau dans un conteneur avec un écran virtuel.

## Plus d'informations

- Dépend de l'[ADR 0001](0001-synchro-livesync-couchdb.md).
- [README de la CLI](https://github.com/vrtmrz/obsidian-livesync/blob/main/src/apps/cli/README.md) et [dépôt du pont](https://github.com/vrtmrz/livesync-bridge).
- Le nom du fichier garde « pont » pour ne pas casser les liens existants.
