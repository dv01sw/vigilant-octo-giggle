#!/bin/sh
set -eu

OUTPUT_PATH="${1:-.env}"

if [ -e "$OUTPUT_PATH" ]; then
  printf '%s already exists; refusing to overwrite it.\n' "$OUTPUT_PATH" >&2
  exit 1
fi

generate_secret() {
  bytes="$1"

  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 "$bytes" | tr -d '\n'
  else
    dd if=/dev/urandom bs="$bytes" count=1 2>/dev/null | base64 | tr -d '\n'
  fi
}

secret_key_base="$(generate_secret 48)"
case_db_password="$(generate_secret 24)"

cat >"$OUTPUT_PATH" <<EOF
SECRET_KEY_BASE="${secret_key_base}"
CASE_DB="casemanager"
CASE_DB_USER="casemanager"
CASE_DB_PASSWORD="${case_db_password}"
DOMAIN="localhost"
MAP_BOX_TOKEN=""
POS_DATABASE_URL=""
EOF

printf 'Wrote %s\n' "$OUTPUT_PATH"
printf 'Set DOMAIN and any optional values before starting the stack.\n'
