#!/usr/bin/env bash
# Opens psql inside the PostgreSQL pod (handy for showing the database).
#   ./scripts/psql.sh                         interactive session
#   ./scripts/psql.sh -c '\dt'                run one command
#   ./scripts/psql.sh <<'SQL' ... SQL         run SQL from a here-document
set -euo pipefail

TTY=()
if [ -t 0 ]; then TTY=(-t); fi

# Single quotes on purpose: $POSTGRES_USER / $POSTGRES_DB must expand INSIDE the pod.
# shellcheck disable=SC2016
exec kubectl -n conduit exec -i "${TTY[@]}" statefulset/postgres -- \
  sh -c 'exec psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" "$@"' sh "$@"
