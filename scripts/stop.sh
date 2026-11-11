#!/usr/bin/env bash
# Stops the port-forward and the Minikube cluster. Data and images are kept.
#   ./scripts/stop.sh             stop the port-forward and the cluster (frees the RAM)
#   ./scripts/stop.sh --forward   stop only the port-forward
set -u

PIDFILE=/tmp/conduit-portforward.pid

if [ -f "$PIDFILE" ]; then
  kill "$(cat "$PIDFILE")" 2>/dev/null || true
  rm -f "$PIDFILE"
fi
pkill -f "port-forward svc/frontend" 2>/dev/null || true
echo "Port-forward stopped"

if [ "${1:-}" != "--forward" ]; then
  minikube stop
  echo
  echo "To also free the memory held by WSL itself, run in Windows PowerShell:  wsl --shutdown"
fi
