---
statut: Accepté
date: 2026-11-06
decideurs: Olivier
---

# Synchroniser le vault avec Self-hosted LiveSync et CouchDB

## Contexte et problème

Le vault Obsidian doit être le même sur l'ordinateur et l'iPhone d'Olivier. Il vit sur le serveur BetClash, en Europe, sans service de synchronisation tiers. Claude et Olivier peuvent modifier la même note à quelques secondes d'écart.

## Facteurs de décision

- Marche bien sur iPhone, pas seulement sur ordinateur.
- Auto-hébergé, sans dépendance hors UE.
- Fusionne les modifications concurrentes au lieu de laisser des conflits à résoudre à la main.
- Tient sur un petit serveur : quelques centaines de Mo de RAM, quelques Go de disque.

## Options envisagées

- Self-hosted LiveSync + CouchDB
- Syncthing
- Git, avec le plugin Obsidian Git et un dépôt sur le serveur
- Obsidian Sync, payant, région Europe

## Décision

Option retenue : « Self-hosted LiveSync + CouchDB », parce que c'est la seule option auto-hébergée fiable sur iPhone et qu'elle fusionne les modifications quand Claude et Olivier touchent la même note.

### Conséquences

- Bien : synchro en temps réel sur l'ordinateur et le téléphone, iOS comme Android.
- Bien : tout reste sur le serveur BetClash, et chaque appareil garde une copie complète du vault.
- Mauvais : deux conteneurs de plus à exploiter, CouchDB et le pont, plus Caddy pour le HTTPS.
- Mauvais : CouchDB stocke le vault en documents, pas en fichiers. Claude a besoin d'une copie Markdown sur le serveur, objet de l'[ADR 0002](0002-pont-livesync-fichiers-serveur.md).
- Mauvais : avec le chiffrement de bout en bout, le pont doit connaître la phrase de passe.

### Confirmation

Une note modifiée sur l'ordinateur apparaît sur l'iPhone en quelques secondes, et inversement. Deux modifications de la même note, faites à quelques secondes d'écart, sont fusionnées sans perte. Le test se joue au déploiement et figure dans le [runbook](../runbook.md).

## Avantages et inconvénients des options

### Self-hosted LiveSync + CouchDB

- Bien : temps réel sur ordinateur et téléphone.
- Bien : fusion des modifications concurrentes.
- Bien : aucune dépendance hors UE.
- Mauvais : complexité moyenne. Il faut CouchDB, ses réglages CORS, et un pont pour obtenir des fichiers.

### Syncthing

- Bien : simple, et les fichiers sont lisibles directement sur le serveur.
- Mauvais : fragile sur iPhone, où il passe par une application tierce payante.

### Git

- Bien : fichiers lisibles sur le serveur, historique en prime.
- Mauvais : synchro par commits, médiocre sur téléphone.
- Mauvais : conflits à résoudre à la main.

### Obsidian Sync

- Bien : rien à installer ni à exploiter, marche partout.
- Mauvais : éditeur canadien, ce n'est plus de l'auto-hébergement.
- Mauvais : le MCP ne peut pas lire les fichiers sans outil en plus.

## Plus d'informations

- [Cadrage](../cadrage.md) et [plan détaillé](https://claude.ai/artifact/U5erbwwK3DnLqGFFNV6SnQ), qui contient le comparatif complet.
- Besoin estimé pour CouchDB : 150 à 300 Mo de RAM.
