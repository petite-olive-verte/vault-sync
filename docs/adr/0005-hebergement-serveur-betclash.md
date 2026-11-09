---
statut: Proposé
date: 2026-11-06
decideurs: Olivier
---

# Héberger sur le serveur BetClash, en Docker Compose isolé

## Contexte et problème

Le vault doit rester en Europe, sur un serveur qu'Olivier contrôle. Le serveur BetClash existe déjà. Il est petit, quelques Go de disque, et fait tourner BetClash. Les quatre services du projet, `couchdb`, `livesync-bridge`, `vault-mcp` et `caddy`, demandent quelques centaines de Mo de RAM et quelques Go de disque, sauvegardes comprises. Un redémarrage ou une panne de l'un des deux projets ne doit pas toucher l'autre.

## Facteurs de décision

- Données en Europe, sur un serveur maîtrisé.
- Aucun effet sur BetClash.
- Pas de coût fixe en plus si le serveur a la place.
- Sauvegardes hors du serveur, en Europe, et testées.

## Options envisagées

- Serveur BetClash, Docker Compose isolé dans `/opt/obsidian-sync`
- Nouveau petit serveur dédié chez un hébergeur européen
- Services ajoutés au Docker Compose de BetClash

## Décision

Option proposée : « Serveur BetClash, Docker Compose isolé ». Le serveur existe et la charge est faible. La décision tient si l'hébergeur est en UE et si la RAM et le disque libres suffisent.

- Dossier `/opt/obsidian-sync`, séparé de BetClash, avec un `.env` en droits 600.
- Conteneurs en `restart: unless-stopped`.
- Chaque nuit, sauvegarde des fichiers du vault et de CouchDB, 14 jours gardés sur le serveur.
- Copie chiffrée hors du serveur, sur un stockage objet Scaleway ou OVHcloud, 90 jours gardés.

### Conséquences

- Bien : aucun serveur de plus à payer ni à mettre à jour.
- Bien : un redémarrage dans `/opt/obsidian-sync` ne touche pas BetClash, et inversement.
- Mauvais : les deux projets partagent la RAM, le disque, et peut-être les ports 80 et 443.
- À vérifier au grill : l'hébergeur et le pays du serveur, la RAM et le disque libres, le réseau Docker, un Caddy partagé avec BetClash ou non, les sous-domaines.

### Confirmation

Le [runbook](../runbook.md) décrit le déploiement, le redémarrage, les sauvegardes et la restauration. Une restauration complète se joue une fois après la mise en place, puis une fois par trimestre.

## Avantages et inconvénients des options

### Serveur BetClash, Docker Compose isolé

- Bien : rien à acheter, charge faible.
- Mauvais : ressources partagées avec BetClash.

### Nouveau serveur dédié en Europe

- Bien : isolation complète.
- Mauvais : un coût mensuel et un serveur de plus à maintenir, pour quelques centaines de Mo de RAM.

### Services ajoutés au Compose de BetClash

- Bien : un seul fichier à déployer.
- Mauvais : un `docker compose down` côté BetClash coupe aussi la synchro du vault, et inversement.

## Dépendances hors UE

Le projet n'utilise que des services européens. Chaque exception est listée ici, avec ce qui transite.

| Dépendance | Pays | Usage | Ce qui transite | Statut |
| --- | --- | --- | --- | --- |
| GitHub | États-Unis | Hébergement du code, des issues et du Project | Code et documentation, aucune note du vault | Assumée |
| Anthropic, claude.ai | États-Unis | Client du serveur MCP | Les notes que Claude lit ou écrit | Assumée, c'est le but du projet |
| Let's Encrypt | États-Unis | Certificats HTTPS que Caddy obtient seul | Les noms de domaine | À confirmer au grill |
| Docker Hub | États-Unis | Images des conteneurs | Aucune note, le serveur télécharge des images | À confirmer au grill |
| Obsidian | Canada | Application sur l'ordinateur et l'iPhone | Aucune note : l'application tourne en local et n'envoie rien sans Obsidian Sync | Assumée |

## Plus d'informations

- [Runbook](../runbook.md)
- [Cadrage](../cadrage.md#questions-pour-le-grill), questions sur le serveur et les sous-domaines
