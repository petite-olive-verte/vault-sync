#!/usr/bin/env bash
# Test d'intégration de deploy/deploy.sh (#8).
#
# Joue deploy.sh contre un hôte SSH de test (deploy/tests/ssh-host) qui pilote
# le Docker de cette machine, avec un Caddy monté comme celui de frankendeploy
# et un faux site BetClash à côté. Vérifie : refus sans .env en 600, premier
# déploiement, second déploiement sans changement, arrêt sur un vault.caddy
# invalide sans toucher au Caddy en service, et aucune valeur du .env affichée.
#
#   bash deploy/tests/deploy-script.sh
#
# Prérequis : Docker avec Compose v2, ssh, curl. Ports 127.0.0.1:2222 et
# 127.0.0.1:18445 libres (TEST_SSH_PORT, TEST_HTTPS_PORT pour en changer).
# Lance un projet Compose « obsidian-sync » sur le Docker local, retiré à la fin.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(dirname "$here")"

export TEST_SSH_PORT="${TEST_SSH_PORT:-2222}"
export TEST_HTTPS_PORT="${TEST_HTTPS_PORT:-18445}"
project=vault-sync-deploytest
compose=(docker compose -p "$project" -f "$here/deploy.compose.yaml")
workdir="$(mktemp -d)"
password="secret-$(openssl rand -hex 12)"
domain=sync.olivier-petit.dev

failures=0
pass() { printf '  ok   %s\n' "$1"; }
fail() { printf '  ÉCHEC %s\n' "$1"; failures=$((failures + 1)); }
check() { # check <libellé> <commande…>, la sortie de la commande est jetée
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then pass "$label"; else fail "$label"; fi
}

created_network=0
cleanup() {
  if [[ $failures -gt 0 ]]; then
    "${compose[@]}" logs --no-color --tail 30 caddy || true
  fi
  remote 'cd /opt/obsidian-sync 2>/dev/null && [ -f compose.yaml ] && docker compose down -v --remove-orphans' >/dev/null 2>&1 || true
  "${compose[@]}" down -v --remove-orphans >/dev/null 2>&1 || true
  if [[ $created_network == 1 ]]; then docker network rm frankendeploy >/dev/null 2>&1 || true; fi
  rm -rf "$workdir"
}
trap cleanup EXIT

cat >"$workdir/ssh_config" <<EOF
Host vault-test
  HostName 127.0.0.1
  Port $TEST_SSH_PORT
  User root
  IdentityFile $workdir/id
  IdentitiesOnly yes
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  LogLevel ERROR
EOF
remote() { ssh -F "$workdir/ssh_config" vault-test "$@"; }

# deploy.sh pointé sur l'hôte de test. Sortie dans $workdir/out, code rendu.
run_deploy() { # run_deploy [dossier deploy/ à utiliser]
  local dir="${1:-$deploy}"
  DEPLOY_HOST=vault-test DEPLOY_SSH_CONFIG="$workdir/ssh_config" \
    CADDY_CONTAINER="$project-caddy-1" \
    bash "$dir/deploy.sh" >"$workdir/out" 2>&1
}
output_has() { grep -q -- "$1" "$workdir/out"; }
no_secret_in_output() { ! grep -q -- "$password" "$workdir/out"; }
remote_missing() { remote "[ ! -e '$1' ]"; }
remote_same() { remote "cmp -s '$1' -" <"$2"; } # remote_same <fichier serveur> <fichier local>
expect_failure() { # expect_failure <libellé> [dossier deploy/]
  if run_deploy "${@:2}"; then fail "$1"; else pass "$1"; fi
}
https_code() { # https_code <hôte> [options curl…]
  local host="$1"; shift
  curl -sk --resolve "$host:$TEST_HTTPS_PORT:127.0.0.1" -o /dev/null -w '%{http_code}' \
    "$@" "https://$host:$TEST_HTTPS_PORT/"
}
couchdb_id() { docker inspect --format '{{.Id}} {{.State.StartedAt}}' obsidian-sync-couchdb-1 2>/dev/null || true; }
caddy_loads() { docker logs "$project-caddy-1" 2>&1 | grep -c '"msg":"load complete"' || true; }
wait_until() { for _ in $(seq 1 30); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
betclash_up() { [[ "$(https_code betclash.olivier-petit.dev)" == 200 ]]; }
couchdb_up() { [[ "$(https_code "$domain" -u "admin:$password")" == 200 ]]; }

echo "Démarrage de l'hôte de test"
docker network inspect frankendeploy >/dev/null 2>&1 || {
  docker network create frankendeploy >/dev/null
  created_network=1
}
ssh-keygen -q -t ed25519 -N '' -f "$workdir/id"
"${compose[@]}" up -d --build --wait --quiet-pull >"$workdir/up.log" 2>&1 || {
  tail -20 "$workdir/up.log"
  exit 1
}
"${compose[@]}" cp "$workdir/id.pub" ssh-host:/root/.ssh/authorized_keys >/dev/null
"${compose[@]}" exec -T ssh-host sh -c 'chown root:root /root/.ssh/authorized_keys && chmod 600 /root/.ssh/authorized_keys'
wait_until remote true
# Le site BetClash, déjà servi par le Caddy partagé.
remote "printf 'betclash.olivier-petit.dev {\n\trespond \"betclash\"\n}\n' > /opt/frankendeploy/caddy/apps/betclash.caddy"
docker exec "$project-caddy-1" caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile >/dev/null 2>&1
wait_until betclash_up

echo "Refus quand le .env du serveur manque ou est mal protégé"
expect_failure "sans .env, deploy.sh échoue"
check "  et dit que le .env manque" output_has ".env manque"
check "  sans rien poser" remote_missing /opt/obsidian-sync/compose.yaml
check "  ni dans le Caddy" remote_missing /opt/frankendeploy/caddy/apps/vault.caddy
remote "printf 'COUCHDB_USER=admin\nCOUCHDB_PASSWORD=$password\nCOUCHDB_DATABASE=vault\n' > /opt/obsidian-sync/.env && chmod 644 /opt/obsidian-sync/.env"
expect_failure ".env en 644 : deploy.sh échoue"
check "  et dit pourquoi" output_has "600"
check "  sans rien poser" remote_missing /opt/obsidian-sync/compose.yaml

echo "Premier déploiement"
remote "chmod 600 /opt/obsidian-sync/.env"
if run_deploy; then pass "deploy.sh réussit"; else fail "deploy.sh réussit"; cat "$workdir/out"; fi
check "  aucune valeur du .env dans la sortie" no_secret_in_output
check "  compose.yaml posé" remote_same /opt/obsidian-sync/compose.yaml "$deploy/compose.yaml"
check "  vault.caddy posé" remote_same /opt/frankendeploy/caddy/apps/vault.caddy "$deploy/vault.caddy"
check "  le .env n'a pas bougé" remote "[ \"\$(stat -c %a /opt/obsidian-sync/.env)\" = 600 ] && grep -q '^COUCHDB_PASSWORD=$password\$' /opt/obsidian-sync/.env"
wait_until couchdb_up || true
check "  CouchDB répond par Caddy, avec les identifiants du .env" couchdb_up
check "  BetClash répond toujours" betclash_up

echo "Second déploiement, sans changement"
before="$(couchdb_id)"
loads="$(caddy_loads)"
if run_deploy; then pass "deploy.sh réussit encore"; else fail "deploy.sh réussit encore"; cat "$workdir/out"; fi
check "  aucune valeur du .env dans la sortie" no_secret_in_output
check "  CouchDB ni recréé ni redémarré" test "$(couchdb_id)" = "$before"
check "  Caddy pas rechargé" test "$(caddy_loads)" = "$loads"
check "  la sortie le dit" output_has "inchangé"

echo "vault.caddy invalide"
cp -R "$deploy" "$workdir/bad"
printf 'sync.olivier-petit.dev {\n\treverse_proxy couchdb:5984 {\n\t\tnimporte_quoi\n\t}\n}\n' >"$workdir/bad/vault.caddy"
printf '\n# changement\n' >>"$workdir/bad/compose.yaml"
loads="$(caddy_loads)"
expect_failure "deploy.sh échoue" "$workdir/bad"
check "  parce que vault.caddy est refusé" output_has "vault.caddy refusé"
check "  le vault.caddy en service n'a pas bougé" remote_same /opt/frankendeploy/caddy/apps/vault.caddy "$deploy/vault.caddy"
check "  compose.yaml n'a pas bougé non plus" remote_same /opt/obsidian-sync/compose.yaml "$deploy/compose.yaml"
check "  Caddy pas rechargé" test "$(caddy_loads)" = "$loads"
check "  BetClash répond toujours" betclash_up
check "  CouchDB répond toujours" couchdb_up

echo
if [[ $failures -gt 0 ]]; then
  echo "$failures vérification(s) en échec"
  exit 1
fi
echo "Tout est vert"
