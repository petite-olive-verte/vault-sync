---
statut: Accepté
date: 2026-11-20
decideurs: Olivier
---

# Héberger sur le serveur BetClash, en Docker Compose isolé

## Contexte et problème

Le vault doit rester en Europe (Union européenne ou Suisse), sur un serveur qu'Olivier contrôle. Le serveur BetClash existe déjà : Infomaniak, Genève, 1 vCPU, 2 Go de RAM dont 1,4 Go disponibles, 8,6 Go de disque libres au 2026-11-20. Il fait tourner BetClash, et son Caddy (frankendeploy) tient déjà les ports 80 et 443. Les services du projet, `couchdb`, `livesync-cli` et `vault-mcp`, demandent quelques centaines de Mo de RAM et quelques Go de disque, sauvegardes comprises. Un redémarrage ou une panne de l'un des deux projets ne doit pas toucher l'autre.

## Facteurs de décision

- Données en Europe, sur un serveur maîtrisé.
- Aucun effet sur BetClash.
- Pas de coût fixe en plus si le serveur a la place.
- Sauvegardes hors du serveur, en Europe, et testées.
- Aucun code tiers ne s'exécute avec les droits root sur l'hôte.

## Options envisagées

- Serveur BetClash, Docker Compose isolé dans `/opt/obsidian-sync`
- Nouveau petit serveur dédié chez un hébergeur européen
- Services ajoutés au Docker Compose de BetClash

## Décision

Option retenue : « Serveur BetClash, Docker Compose isolé ». Le serveur existe, la charge est faible, et la Suisse compte comme européenne pour ce projet : l'Union européenne y reconnaît un niveau de protection des données équivalent.

- Dossier `/opt/obsidian-sync`, séparé de BetClash, avec un `.env` en droits 600. Conteneurs en `restart: unless-stopped`.
- HTTPS par le Caddy partagé de frankendeploy : un fichier `vault.caddy` dans `/opt/frankendeploy/caddy/apps/`, et les conteneurs exposés rejoignent un réseau Docker partagé avec ce Caddy. Le Compose du coffre n'a pas de Caddy à lui.
- Sous-domaines `sync.olivier-petit.dev` (CouchDB) et `mcp.olivier-petit.dev` (MCP), en DNS seul chez Cloudflare, sans proxy : Cloudflare ne voit pas le trafic.
- Déploiement depuis le Mac d'Olivier : `deploy/deploy.sh` passe par SSH, construit sur le serveur et relance le Compose. Aucune clé du serveur ni aucun secret sur GitHub. La CI GitHub Actions ne joue que les tests.
- Chaque nuit, une sauvegarde restic des fichiers du vault et de CouchDB, 14 jours gardés sur le serveur. Une copie chiffrée par restic part sur le stockage S3 d'Infomaniak (Swiss Backup ou Object Storage, choisi à l'issue des sauvegardes), où elle est gardée 90 jours.
- Surveillance par healthchecks.io (Lettonie) : une sonde attend le signal de la sauvegarde de nuit, l'autre vérifie toutes les 15 minutes qu'un fichier témoin écrit dans le coffre arrive dans CouchDB. Un silence envoie un e-mail. Le fichier témoin vit dans un dossier exclu de la synchro vers les appareils.
- Le serveur n'héberge pas de runner de CI. Celui d'abcrows-app y a tourné du 2026-11-11 au 2026-11-19, avec les droits root sur l'hôte ; il a été retiré avant l'installation du coffre (vault-sync#1).

### Conséquences

- Bien : aucun serveur de plus à payer ni à mettre à jour.
- Bien : un redémarrage dans `/opt/obsidian-sync` ne touche pas BetClash, et inversement.
- Bien : un seul fournisseur et une seule facture pour le serveur et les sauvegardes.
- Mauvais : les deux projets partagent la RAM, le disque et le Caddy. Une erreur dans `vault.caddy` peut empêcher Caddy de recharger sa configuration, BetClash compris : on valide le fichier avant de recharger.
- Mauvais : le serveur et ses sauvegardes dépendent du même compte Infomaniak. Risque accepté : le Mac et l'iPhone gardent chacun une copie complète du vault.

### Confirmation

Le [runbook](../runbook.md) décrit le déploiement, le redémarrage, les sauvegardes et la restauration. Une restauration complète se joue une fois après la mise en place, puis une fois par trimestre. Couper la CLI LiveSync déclenche l'e-mail de la sonde de synchro.

## Avantages et inconvénients des options

### Serveur BetClash, Docker Compose isolé

- Bien : rien à acheter, charge faible.
- Mauvais : ressources et Caddy partagés avec BetClash.

### Nouveau serveur dédié en Europe

- Bien : isolation complète.
- Mauvais : un coût mensuel et un serveur de plus à maintenir, pour quelques centaines de Mo de RAM.

### Services ajoutés au Compose de BetClash

- Bien : un seul fichier à déployer.
- Mauvais : un `docker compose down` côté BetClash coupe aussi la synchro du vault, et inversement.

## Dépendances hors Europe

Le projet n'utilise que des services européens (Union européenne ou Suisse). Chaque exception est listée ici, avec ce qui transite.

| Dépendance | Pays | Usage | Ce qui transite | Statut |
| --- | --- | --- | --- | --- |
| GitHub | États-Unis | Code, issues, CI des tests, image de la CLI LiveSync (ghcr.io) | Code et documentation, aucune note du vault | Assumée |
| Anthropic, claude.ai | États-Unis | Client du serveur MCP | Les notes que Claude lit ou écrit | Assumée, c'est le but du projet |
| Let's Encrypt | États-Unis | Certificats HTTPS obtenus par le Caddy partagé | Les noms de domaine | Assumée |
| Docker Hub | États-Unis | Image de CouchDB ; images de Caddy et de `docker:cli` pour les tests et la CI | Aucune note, le serveur télécharge des images | Assumée |
| Alpine Linux (`dl-cdn.alpinelinux.org`, servi par Fastly) | États-Unis | Paquets de l'hôte SSH de test de `deploy.sh`, en local et en CI | Aucune note : des paquets téléchargés pour les tests | Assumée |
| Cloudflare | États-Unis | DNS de `olivier-petit.dev`, sans proxy | Les noms de domaine | Assumée |
| Obsidian | Canada | Application sur l'ordinateur et l'iPhone | Aucune note : l'application tourne en local et n'envoie rien sans Obsidian Sync | Assumée |

## Plus d'informations

- [Runbook](../runbook.md)
- Grill du 2026-11-20 : Suisse, Caddy partagé, sous-domaines, sauvegardes chez Infomaniak, sondes, dépendances.
