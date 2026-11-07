#!/usr/bin/env bash
# Builds both images INSIDE Minikube's Docker daemon (one copy on disk, no registry)
# and deploys the three tiers. Safe to re-run: it is also the "update" command.
set -euo pipefail
cd "$(dirname "$0")/.."

NS=conduit
TAG=${TAG:-$(git rev-parse --short HEAD 2>/dev/null || echo dev)}
# Uncommitted changes -> unique tag, otherwise Kubernetes would see "same image" and not roll out.
if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
  TAG="$TAG-dirty$(date +%H%M%S)"
fi

if ! minikube status >/dev/null 2>&1; then
  echo ">> Starting Minikube"
  minikube start --driver=docker --container-runtime=docker --cpus=2 --memory=3072
fi

echo ">> Namespace + secrets"
kubectl apply -f deploy/k8s/00-namespace.yaml
if ! kubectl -n "$NS" get secret conduit-secrets >/dev/null 2>&1; then
  # Random values, created once. Never written to git.
  kubectl -n "$NS" create secret generic conduit-secrets \
    --from-literal=POSTGRES_DB=conduit \
    --from-literal=POSTGRES_USER=conduit \
    --from-literal=POSTGRES_PASSWORD="$(openssl rand -hex 16)" \
    --from-literal=JWT_KEY="$(openssl rand -hex 32)"
fi

echo ">> Building images (tag: $TAG)"
eval "$(minikube -p minikube docker-env)"
docker build -f deploy/docker/backend.Dockerfile  -t "conduit-backend:$TAG"  .
docker build -f deploy/docker/frontend.Dockerfile -t "conduit-frontend:$TAG" .
docker image prune -f >/dev/null    # drop dangling layers to save disk
docker builder prune -f >/dev/null  # drop unused build cache to save disk

echo ">> Applying manifests"
for f in deploy/k8s/*.yaml; do
  sed "s/__TAG__/$TAG/g" "$f" | kubectl apply -f -
done

echo ">> Waiting for rollout"
kubectl -n "$NS" rollout status statefulset/postgres --timeout=240s
kubectl -n "$NS" rollout status deployment/backend  --timeout=240s
kubectl -n "$NS" rollout status deployment/frontend --timeout=120s

echo ">> Removing old image versions from Minikube (saves disk)"
docker images --format '{{.Repository}}:{{.Tag}}' \
  | grep -E '^conduit-(backend|frontend):' | grep -v ":$TAG\$" \
  | xargs -r docker rmi >/dev/null 2>&1 || true

echo
kubectl -n "$NS" get pods
echo
echo "Open the site:  kubectl -n $NS port-forward svc/frontend 8080:80   ->  http://localhost:8080"
