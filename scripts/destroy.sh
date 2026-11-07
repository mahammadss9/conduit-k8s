#!/usr/bin/env bash
# ./scripts/destroy.sh         -> remove the app and its data (cluster stays)
# ./scripts/destroy.sh --all   -> delete the whole Minikube cluster + its cache (frees the most disk)
set -euo pipefail

case "${1:-}" in
  --all) minikube delete --purge ;;
  *)     kubectl delete namespace conduit --ignore-not-found ;;
esac
