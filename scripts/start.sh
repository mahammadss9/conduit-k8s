#!/usr/bin/env bash
# One command to bring the whole project up, also after a reboot or "wsl --shutdown":
#   Docker -> Minikube -> application (deployed if missing) -> wait until ready -> http://localhost:8080
#
#   ./scripts/start.sh            start everything
#   ./scripts/start.sh --deploy   also rebuild the images and redeploy (after code changes)
#   PORT=9090 ./scripts/start.sh  use another local port
set -euo pipefail
cd "$(dirname "$0")/.."

NS=conduit
PORT=${PORT:-8080}
WAIT_TRIES=${WAIT_TRIES:-60}      # x 3 seconds
PIDFILE=/tmp/conduit-portforward.pid
LOGFILE=/tmp/conduit-portforward.log
FORCE_DEPLOY=0
if [ "${1:-}" = "--deploy" ]; then FORCE_DEPLOY=1; fi

step() { printf '\n>> %s\n' "$*"; }

stop_forward() {
  if [ -f "$PIDFILE" ]; then
    kill "$(cat "$PIDFILE")" 2>/dev/null || true
    rm -f "$PIDFILE"
  fi
  pkill -f "port-forward svc/frontend" 2>/dev/null || true
}

step "Docker"
if ! docker info >/dev/null 2>&1; then
  echo "Docker daemon is not running, starting it..."
  sudo systemctl start docker 2>/dev/null || sudo service docker start
  for _ in $(seq 1 30); do
    if docker info >/dev/null 2>&1; then break; fi
    sleep 1
  done
fi
if ! docker info >/dev/null 2>&1; then
  echo "Docker is not reachable. If you see 'permission denied', run:"
  echo "  sudo usermod -aG docker \$USER && newgrp docker"
  exit 1
fi
echo "Docker is ready"

step "Minikube"
if minikube status >/dev/null 2>&1; then
  echo "Cluster is already running"
else
  minikube start --driver=docker --container-runtime=docker --cpus=2 --memory=3072
fi

step "Application"
if [ "$FORCE_DEPLOY" = 1 ] \
   || ! kubectl get namespace "$NS" >/dev/null 2>&1 \
   || ! kubectl -n "$NS" get deployment backend >/dev/null 2>&1; then
  echo "Deploying (first run or --deploy)"
  ./scripts/deploy.sh
else
  echo "Already deployed, waiting for the pods to come back"
  kubectl -n "$NS" rollout status statefulset/postgres --timeout=240s || true
  kubectl -n "$NS" rollout status deployment/backend --timeout=240s || true
  kubectl -n "$NS" rollout status deployment/frontend --timeout=240s || true
fi

step "Opening the site on http://localhost:$PORT"
stop_forward
# A small loop keeps the port-forward alive: it reconnects when a pod is replaced.
nohup bash -c "while true; do kubectl -n $NS port-forward svc/frontend $PORT:80; sleep 1; done" \
  >"$LOGFILE" 2>&1 &
echo $! >"$PIDFILE"

# End-to-end check: browser port -> nginx -> backend -> PostgreSQL.
ok=0
for _ in $(seq 1 "$WAIT_TRIES"); do
  if curl -fsS "http://localhost:$PORT/api/tags" >/dev/null 2>&1; then ok=1; break; fi
  sleep 3
done
if [ "$ok" != 1 ]; then
  echo "The site did not become ready in time."
  kubectl -n "$NS" get pods || true
  echo "--- port-forward log:"
  tail -n 5 "$LOGFILE" || true
  exit 1
fi

echo
echo "READY:  http://localhost:$PORT"
echo "Check:  ./scripts/smoke-test.sh http://localhost:$PORT"
echo "Stop:   ./scripts/stop.sh"
