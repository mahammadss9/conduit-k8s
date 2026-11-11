# Conduit on Kubernetes (Minikube)

A full-stack "Medium clone" (articles, comments, favorites, tags, follows, JWT auth)
packaged as a **3-tier application** and deployed to a local **Minikube** cluster.

The focus of this repository is the **delivery layer**: containers, Kubernetes manifests,
secrets handling, health checks, automation scripts and CI.

```
 Browser
    |  http://localhost:8080  (kubectl port-forward)
    v
+-------------------------+        +---------------------------+        +----------------------+
| frontend  (Deployment)  |  /api  | backend  (Deployment)     |  5432  | postgres (StatefulSet)|
| nginx + React build     | -----> | Node.js / Express 5       | -----> | PostgreSQL 16         |
| Service: NodePort :80   |        | Service: ClusterIP :3001  |        | headless Service + PVC|
+-------------------------+        +---------------------------+        +----------------------+
```

## Architecture

![Architecture diagram](docs/images/architecture.png)

## Stack

| Tier     | Technology                                   |
|----------|----------------------------------------------|
| Web      | React 19, Vite 7, served by nginx (alpine)   |
| API      | Node.js 22, Express 5, Sequelize 6, JWT      |
| Database | PostgreSQL 16 on a PersistentVolumeClaim     |
| Platform | Docker, Minikube, kubectl, GitHub Actions    |

## What the delivery layer does

- **Multi-stage Docker builds**: the frontend image contains only nginx + static files; the backend image contains only production dependencies and runs as a non-root user.
- **Images are built inside Minikube's Docker daemon**: no registry needed and only one copy of each image on disk.
- **Secrets are generated at deploy time** (`openssl rand`) and live only in the cluster, never in git.
- **Startup ordering**: the backend waits for PostgreSQL in an init container (the app does not retry the first DB connection).
- **Probes**: readiness for the API checks a DB-backed endpoint, so a pod is "ready" only when the database path works.
- **Resource requests/limits** on every container; the whole stack fits comfortably on a laptop.
- **Smoke test** (`scripts/smoke-test.sh`) exercises the real user flow through nginx: register, login, create article, comment, like.

## Quick start

Requirements: Linux or WSL2, ~10 GB free disk, 4 GB RAM available to the VM.

```bash
./scripts/check-env.sh        # what is installed, what is missing
./scripts/install-tools.sh    # installs only the missing tools
./scripts/deploy.sh           # starts Minikube, builds images, deploys all three tiers
kubectl -n conduit port-forward svc/frontend 8080:80
# open http://localhost:8080
./scripts/smoke-test.sh       # in a second terminal
```

Update after a code change: run `./scripts/deploy.sh` again (the image tag is the git commit SHA, so Kubernetes rolls out a new version).
Remove everything: `./scripts/destroy.sh` (app and data) or `./scripts/destroy.sh --all` (whole cluster).

## Start and stop

```bash
./scripts/start.sh      # Docker -> Minikube -> app -> http://localhost:8080 (also after a reboot)
./scripts/stop.sh       # stop the cluster and free the memory (data is kept)
./scripts/psql.sh       # open psql inside the database pod
```

## Repository layout

```
backend/            Express API (application code, from upstream)
frontend/           React app (application code, from upstream)
deploy/docker/      Dockerfiles and nginx.conf
deploy/k8s/         Namespace, PostgreSQL StatefulSet, backend and frontend Deployments/Services
scripts/            check-env, install-tools, start, stop, deploy, smoke-test, psql, destroy
.github/workflows/  CI: build frontend + both images on every push
docs/               Original upstream README
```

## Credits and license

The application code (`backend/`, `frontend/`) comes from
[TonyMckes/conduit-realworld-example-app](https://github.com/TonyMckes/conduit-realworld-example-app),
an implementation of the [RealWorld](https://github.com/gothinkster/realworld) spec, released under the MIT license
(see `LICENSE`). Everything under `deploy/`, `scripts/` and `.github/` is the deployment layer added in this repository.
