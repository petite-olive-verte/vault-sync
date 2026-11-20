#!/usr/bin/env bash
# Met à jour la pile du vault sur le serveur BetClash, depuis le Mac (#8).
#
#   deploy/deploy.sh
#
# Envoie compose.yaml, vault.caddy et deploy-remote.sh par une seule connexion
# SSH, puis lance deploy-remote.sh sur le serveur : il vérifie le .env sans le
# lire, valide vault.caddy avant de rien toucher, ne remplace que ce qui a
# changé, et ne recharge le Caddy partagé que si vault.caddy change.
# Rejouable : un second lancement ne change rien.
#
# Variables :
#   DEPLOY_HOST        hôte SSH (betclash par défaut, voir ~/.ssh/config)
#   DEPLOY_SSH_CONFIG  fichier de configuration SSH à utiliser à la place du vôtre
#   CADDY_CONTAINER    conteneur du Caddy partagé (caddy par défaut)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
host="${DEPLOY_HOST:-betclash}"
caddy_container="${CADDY_CONTAINER:-caddy}"

ssh_options=()
if [[ -n "${DEPLOY_SSH_CONFIG:-}" ]]; then
  ssh_options=(-F "$DEPLOY_SSH_CONFIG")
fi

for file in compose.yaml vault.caddy deploy-remote.sh; do
  [[ -f "$here/$file" ]] || { echo "deploy.sh : $here/$file manque" >&2; exit 1; }
done
if [[ ! "$caddy_container" =~ ^[A-Za-z0-9_.-]+$ ]]; then
  echo "deploy.sh : CADDY_CONTAINER invalide : $caddy_container" >&2
  exit 1
fi

echo "→ Déploiement sur $host"
# Les fichiers voyagent dans une archive sur l'entrée standard ; le dossier de
# travail distant disparaît à la fin, réussite ou échec.
# CADDY_CONTAINER s'expanse ici, côté Mac, exprès : son nom est vérifié plus haut.
# shellcheck disable=SC2029
# Sans attributs étendus : ceux de macOS font râler le tar du serveur.
COPYFILE_DISABLE=1 tar --no-xattrs -C "$here" -cf - compose.yaml vault.caddy deploy-remote.sh |
  ssh ${ssh_options[@]+"${ssh_options[@]}"} "$host" \
    "work=\$(mktemp -d) && trap 'rm -rf \"\$work\"' EXIT && tar -xf - -C \"\$work\" && CADDY_CONTAINER=$caddy_container bash \"\$work/deploy-remote.sh\" \"\$work\""
