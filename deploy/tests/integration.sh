#!/usr/bin/env bash
# Test d'intégration de CouchDB derrière Caddy (#7).
#
# Monte deploy/compose.yaml avec un Caddy de test qui charge deploy/vault.caddy
# comme le Caddy de frankendeploy le charge sur le serveur, puis vérifie depuis
# l'extérieur, en HTTPS, ce qu'attend LiveSync.
#
#   bash deploy/tests/integration.sh
#
# Prérequis : Docker avec Compose v2, curl, jq. Le port 127.0.0.1:18443 doit
# être libre (TEST_HTTPS_PORT pour en changer).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(dirname "$here")"

export COMPOSE_PROJECT_NAME=vault-sync-test
export TEST_HTTPS_PORT="${TEST_HTTPS_PORT:-18443}"
export COUCHDB_USER=admin
# Généré à chaque run, avec des caractères que le shell et curl doivent
# transmettre tels quels.
COUCHDB_PASSWORD="t3st-$(openssl rand -hex 12)-:@%"
export COUCHDB_PASSWORD
export COUCHDB_DATABASE=vault

domain=sync.olivier-petit.dev
base="https://$domain:$TEST_HTTPS_PORT"
compose=(docker compose -f "$deploy/compose.yaml" -f "$here/compose.test.yaml")
workdir="$(mktemp -d)"

failures=0
pass() { printf '  ok   %s\n' "$1"; }
fail() { printf '  ÉCHEC %s\n' "$1"; failures=$((failures + 1)); }
check() { # check <libellé> <commande…>, la sortie de la commande est jetée
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then pass "$label"; else fail "$label"; fi
}

cleanup() {
  if [[ $failures -gt 0 || ${KEEP_STACK:-0} == 1 ]]; then
    "${compose[@]}" logs --no-color --tail 40 || true
  fi
  "${compose[@]}" down -v --remove-orphans >/dev/null 2>&1 || true
  rm -rf "$workdir"
}
trap cleanup EXIT

# Requête HTTPS sur le domaine public, résolu vers le Caddy de test.
# Écrit les en-têtes dans $workdir/headers et le corps dans $workdir/body,
# affiche le code HTTP.
request() {
  curl -sS --resolve "$domain:$TEST_HTTPS_PORT:127.0.0.1" \
    --cacert "$workdir/root.crt" \
    -D "$workdir/headers" -o "$workdir/body" -w '%{http_code}' "$@"
}
authed() { request -u "$COUCHDB_USER:$COUCHDB_PASSWORD" "$@"; }
wait_until() { # wait_until <commande…> : la rejoue jusqu'à 30 s
  for _ in $(seq 1 30); do
    "$@" >/dev/null 2>&1 && return 0
    sleep 1
  done
  return 1
}
couchdb_ready() { [[ "$(authed "$base/")" == 200 ]]; }
header() { # header <nom> : valeur de l'en-tête de la dernière réponse
  grep -i "^$1:" "$workdir/headers" | head -1 | cut -d: -f2- | tr -d '\r' | sed 's/^ *//'
}

echo "Fichier de production (deploy/compose.yaml)"
prod_config="$(docker compose -f "$deploy/compose.yaml" config --format json)"
check "aucun port publié sur l'hôte" \
  test "$(jq '[.services[] | select(.ports != null)] | length' <<<"$prod_config")" = 0
check "couchdb rejoint le réseau externe de Caddy, frankendeploy" \
  test "$(jq -r '.networks.frankendeploy | "\(.external) \(.name)"' <<<"$prod_config")" = "true frankendeploy"
check "couchdb est sur le réseau frankendeploy" \
  jq -e '.services.couchdb.networks | has("frankendeploy")' <<<"$prod_config"
check "image de CouchDB épinglée (ni latest ni tag majeur seul)" \
  grep -Eq '^couchdb:[0-9]+\.[0-9]+\.[0-9]+$' <<<"$(jq -r '.services.couchdb.image' <<<"$prod_config")"
check "couchdb redémarre seul (unless-stopped)" \
  test "$(jq -r '.services.couchdb.restart' <<<"$prod_config")" = unless-stopped

echo "vault.caddy"
check "caddy validate accepte la configuration" \
  "${compose[@]}" run --rm --no-deps -T caddy \
    caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile

echo "Démarrage de la pile de test"
# Pas de --wait : il échoue sur couchdb-init, qui s'arrête une fois la base
# créée. On attend sa fin, comme on le fera au déploiement.
"${compose[@]}" up -d --quiet-pull >/dev/null 2>&1
check "couchdb-init crée la base et s'arrête sans erreur" \
  test "$(docker wait "$("${compose[@]}" ps -a -q couchdb-init)")" = 0
# Caddy crée son autorité locale au premier certificat : on lui laisse le temps.
wait_until "${compose[@]}" cp caddy:/data/caddy/pki/authorities/local/root.crt "$workdir/root.crt" || true
wait_until couchdb_ready || true

echo "CouchDB en HTTPS derrière Caddy"
code="$(authed "$base/" || true)"
check "GET / authentifié répond 200" test "$code" = 200
check "GET / renvoie la bannière CouchDB" \
  test "$(jq -r .couchdb "$workdir/body" 2>/dev/null)" = Welcome
uuid="$(jq -r .uuid "$workdir/body" 2>/dev/null || true)"
check "GET / anonyme est refusé (401)" test "$(request "$base/")" = 401
check "la base $COUCHDB_DATABASE existe" test "$(authed "$base/$COUCHDB_DATABASE")" = 200
check "CouchDB répond sur /_up" test "$(authed "$base/_up")" = 200
authed "$base/_membership" >/dev/null
check "un seul nœud dans le cluster" \
  test "$(jq '.cluster_nodes | length' "$workdir/body")" = 1
check "base système _users créée" test "$(authed "$base/_users")" = 200

echo "Réglages demandés par LiveSync"
config_value() { authed "$base/_node/_local/_config/$1" >/dev/null; jq -r . "$workdir/body"; }
check "max_http_request_size = 4294967296" \
  test "$(config_value chttpd/max_http_request_size)" = 4294967296
check "max_document_size = 50000000" \
  test "$(config_value couchdb/max_document_size)" = 50000000
check "chttpd/require_valid_user = true" \
  test "$(config_value chttpd/require_valid_user)" = true
check "chttpd_auth/require_valid_user = true" \
  test "$(config_value chttpd_auth/require_valid_user)" = true

echo "CORS"
preflight() { # preflight <origine>
  request -X OPTIONS "$base/$COUCHDB_DATABASE" \
    -H "Origin: $1" \
    -H 'Access-Control-Request-Method: PUT' \
    -H 'Access-Control-Request-Headers: authorization, content-type'
}
for origin in app://obsidian.md capacitor://localhost http://localhost; do
  code="$(preflight "$origin" || true)"
  # Un préflight réussi demande un statut 2xx ; CouchDB répond 204.
  check "OPTIONS depuis $origin répond 2xx" grep -q '^2' <<<"$code"
  check "  Access-Control-Allow-Origin: $origin" \
    test "$(header Access-Control-Allow-Origin)" = "$origin"
  check "  Access-Control-Allow-Credentials: true" \
    test "$(header Access-Control-Allow-Credentials)" = true
  check "  PUT autorisé" grep -q PUT <<<"$(header Access-Control-Allow-Methods)"
  check "  en-tête authorization autorisé" \
    grep -qi authorization <<<"$(header Access-Control-Allow-Headers)"
done
authed -H 'Origin: app://obsidian.md' "$base/$COUCHDB_DATABASE" >/dev/null
check "GET authentifié depuis app://obsidian.md porte Access-Control-Allow-Origin" \
  test "$(header Access-Control-Allow-Origin)" = app://obsidian.md
preflight https://evil.example >/dev/null
check "une origine inconnue ne reçoit pas Access-Control-Allow-Origin" \
  test -z "$(header Access-Control-Allow-Origin)"

echo "Persistance et initialisation rejouable"
check "l'initialisation se rejoue sans erreur, base déjà là" \
  "${compose[@]}" run --rm -T couchdb-init
"${compose[@]}" up -d --wait --force-recreate couchdb >/dev/null 2>&1
wait_until couchdb_ready || true
authed "$base/" >/dev/null
check "l'uuid du serveur survit à la recréation du conteneur" \
  test "$(jq -r .uuid "$workdir/body")" = "$uuid"
check "la base survit à la recréation du conteneur" \
  test "$(authed "$base/$COUCHDB_DATABASE")" = 200

echo
if [[ $failures -gt 0 ]]; then
  echo "$failures vérification(s) en échec"
  exit 1
fi
echo "Tout est vert"
