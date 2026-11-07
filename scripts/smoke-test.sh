#!/usr/bin/env bash
# End-to-end check through the public entrypoint:
# UI loads -> register -> login -> create article -> read it -> comment -> like -> delete article.
# Usage: ./scripts/smoke-test.sh [base-url]      (default http://localhost:8080)
# It leaves one throwaway user behind (the API has no "delete user").
set -euo pipefail

BASE=${1:-http://localhost:8080}
CHECK_UI=${CHECK_UI:-1}
STAMP=$(date +%s)
H='Content-Type: application/json'

step() { printf '  %-28s' "$1"; }
pass() { echo "OK"; }
die()  { echo "FAIL ($1)"; exit 1; }
token_of() { grep -o '"token":"[^"]*"' | head -1 | cut -d'"' -f4; }

echo "Smoke test against $BASE"

if [ "$CHECK_UI" = "1" ]; then
  step "frontend serves index.html"
  curl -fsS "$BASE/" | grep -q '<div id="root">' || die "no React root in /"
  pass
fi

step "register"
TOKEN=$(curl -fsS -X POST "$BASE/api/users" -H "$H" \
  -d "{\"user\":{\"username\":\"smoke$STAMP\",\"email\":\"smoke$STAMP@example.com\",\"password\":\"smoke-pass-1\"}}" | token_of)
[ -n "$TOKEN" ] || die "no token"; pass

step "login"
TOKEN=$(curl -fsS -X POST "$BASE/api/users/login" -H "$H" \
  -d "{\"user\":{\"email\":\"smoke$STAMP@example.com\",\"password\":\"smoke-pass-1\"}}" | token_of)
[ -n "$TOKEN" ] || die "no token"; pass

AUTH="Authorization: Token $TOKEN"

step "create article"
curl -fsS -X POST "$BASE/api/articles" -H "$H" -H "$AUTH" \
  -d "{\"article\":{\"title\":\"Smoke $STAMP\",\"description\":\"d\",\"body\":\"b\",\"tagList\":[\"smoke\"]}}" \
  | grep -q "\"slug\":\"smoke-$STAMP\"" || die "article not created"; pass

SLUG="smoke-$STAMP"

step "read article back"
curl -fsS "$BASE/api/articles/$SLUG" -H "$AUTH" | grep -q "Smoke $STAMP" || die "not found"; pass

step "comment"
curl -fsS -X POST "$BASE/api/articles/$SLUG/comments" -H "$H" -H "$AUTH" \
  -d '{"comment":{"body":"hello"}}' | grep -q '"body":"hello"' || die "no comment"; pass

step "favorite"
curl -fsS -X POST "$BASE/api/articles/$SLUG/favorite" -H "$AUTH" | grep -q '"favorited":true' || die "not favorited"; pass

step "delete article"
curl -fsS -o /dev/null -X DELETE "$BASE/api/articles/$SLUG" -H "$AUTH" || die "delete failed"; pass

echo "All checks passed."
