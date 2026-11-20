#!/usr/bin/env bash
# Partie serveur de deploy.sh : ne se lance pas à la main.
#
#   deploy-remote.sh <dossier où deploy.sh a déposé les fichiers>
#
# Le .env du serveur n'est jamais lu, copié ni affiché : on vérifie seulement
# qu'il existe et qu'il est en 600. Docker Compose le lit lui-même.
set -euo pipefail

work="$1"
vault_dir=/opt/obsidian-sync
caddy_apps=/opt/frankendeploy/caddy/apps
caddy="${CADDY_CONTAINER:?fourni par deploy.sh}"
# Montages du conteneur caddy de frankendeploy (relevés le 2026-11-20).
caddy_config=/etc/caddy/Caddyfile
caddy_apps_inside=/config/apps

step() { echo "→ $*"; }
die() { echo "✗ $*" >&2; exit 1; }

step "Vérification du .env"
[[ -f "$vault_dir/.env" ]] ||
  die "$vault_dir/.env manque : le créer une fois sur le serveur (voir docs/runbook.md, Déploiement)"
mode="$(stat -c %a "$vault_dir/.env")"
[[ "$mode" == 600 ]] || die "$vault_dir/.env est en $mode, il doit être en 600 : chmod 600 $vault_dir/.env"

compose_changed=1
cmp -s "$work/compose.yaml" "$vault_dir/compose.yaml" && compose_changed=0
caddy_changed=1
cmp -s "$work/vault.caddy" "$caddy_apps/vault.caddy" && caddy_changed=0

# Avant de rien toucher : un vault.caddy invalide posé dans apps/ ferait
# échouer le prochain rechargement de Caddy, celui de BetClash compris. On
# valide donc le candidat dans une configuration de travail : le Caddyfile de
# frankendeploy tel quel, sauf son import de apps/, remplacé par les autres
# sites et le candidat à la place du vault.caddy en service. Si le Caddyfile
# ou les montages ne sont plus ceux attendus, on s'arrête aussi.
if [[ $caddy_changed == 1 ]]; then
  step "Validation de vault.caddy dans le Caddy partagé"
  trap 'docker exec "$caddy" rm -f /tmp/vault.caddy.candidat /tmp/validation.Caddyfile /tmp/validation.log >/dev/null 2>&1 || true' EXIT
  docker cp "$work/vault.caddy" "$caddy:/tmp/vault.caddy.candidat" >/dev/null
  docker exec "$caddy" sh -c "
    [ -d $caddy_apps_inside ] || { echo '$caddy_apps_inside absent du conteneur'; exit 1; }
    grep -qFx 'import $caddy_apps_inside/*.caddy' $caddy_config ||
      { echo '$caddy_config n importe plus $caddy_apps_inside/*.caddy'; exit 1; }
    { grep -vFx 'import $caddy_apps_inside/*.caddy' $caddy_config
      for f in $caddy_apps_inside/*.caddy; do [ \"\$f\" = $caddy_apps_inside/vault.caddy ] || echo \"import \$f\"; done
      echo 'import /tmp/vault.caddy.candidat'
    } > /tmp/validation.Caddyfile
    caddy validate --config /tmp/validation.Caddyfile --adapter caddyfile >/tmp/validation.log 2>&1 \
      || { tail -5 /tmp/validation.log; exit 1; }" ||
    die "vault.caddy refusé par caddy validate : rien n'a été modifié sur le serveur"
fi

if [[ $compose_changed == 1 ]]; then
  step "compose.yaml mis à jour"
  install -m 644 "$work/compose.yaml" "$vault_dir/compose.yaml"
else
  step "compose.yaml inchangé"
fi

cd "$vault_dir"
step "Images"
docker compose pull --quiet
step "Conteneurs"
docker compose up -d --remove-orphans
# docker wait, pas docker compose wait : celui-ci ne trouve plus le conteneur
# si l'initialisation a déjà fini. docker wait rend son code de sortie dans
# tous les cas.
init_code="$(docker wait "$(docker compose ps -a -q couchdb-init)")"
[[ "$init_code" == 0 ]] || die "couchdb-init a échoué (code $init_code) : docker compose logs couchdb-init"

if [[ $caddy_changed == 1 ]]; then
  step "vault.caddy posé, rechargement du Caddy partagé"
  had_previous=0
  if [[ -f "$caddy_apps/vault.caddy" ]]; then
    cp "$caddy_apps/vault.caddy" "$work/vault.caddy.precedent"
    had_previous=1
  fi
  install -m 644 "$work/vault.caddy" "$caddy_apps/vault.caddy"
  if ! docker exec "$caddy" caddy reload --config "$caddy_config" --adapter caddyfile >/dev/null 2>&1; then
    # Caddy garde la configuration en service ; on remet apps/ dans l'état où
    # il l'a chargée, pour que le prochain rechargement, celui de BetClash
    # compris, ne bute pas sur ce fichier.
    if [[ $had_previous == 1 ]]; then
      install -m 644 "$work/vault.caddy.precedent" "$caddy_apps/vault.caddy"
    else
      rm -f "$caddy_apps/vault.caddy"
    fi
    die "le rechargement de Caddy a échoué, l'ancien vault.caddy est remis : docker logs $caddy --tail 20"
  fi
else
  step "vault.caddy inchangé, Caddy pas rechargé"
fi

step "État"
docker compose ps --format 'table {{.Service}}\t{{.Status}}'
