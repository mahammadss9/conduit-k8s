#!/usr/bin/env bash
# Installs only what is missing (Debian/Ubuntu, incl. WSL): git, curl, openssl,
# Docker, kubectl, Minikube, GitHub CLI.
set -euo pipefail

have() { command -v "$1" >/dev/null 2>&1; }

sudo apt-get update -y
sudo apt-get install -y git curl ca-certificates wget openssl

if ! have docker; then
  echo ">> Installing Docker"
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker "$USER"
  NEED_RELOGIN=1
fi

if ! sudo docker info >/dev/null 2>&1; then
  echo ">> Starting Docker daemon"
  sudo systemctl enable --now docker 2>/dev/null || sudo service docker start
fi

if ! have kubectl; then
  echo ">> Installing kubectl"
  ver=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
  curl -fsSLo /tmp/kubectl "https://dl.k8s.io/release/${ver}/bin/linux/amd64/kubectl"
  sudo install -m 0755 /tmp/kubectl /usr/local/bin/kubectl
  rm -f /tmp/kubectl
fi

if ! have minikube; then
  echo ">> Installing Minikube"
  curl -fsSLo /tmp/minikube https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
  sudo install -m 0755 /tmp/minikube /usr/local/bin/minikube
  rm -f /tmp/minikube
fi

if ! have gh; then
  echo ">> Installing GitHub CLI"
  sudo mkdir -p -m 755 /etc/apt/keyrings
  wget -qO- https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  sudo apt-get update -y
  sudo apt-get install -y gh
fi

echo
echo "Done. Versions:"
docker --version
kubectl version --client
minikube version --short
gh --version | head -1

if [ "${NEED_RELOGIN:-0}" = "1" ]; then
  echo
  echo "IMPORTANT: Docker was just installed. Run 'newgrp docker' (or reopen the terminal)"
  echo "so that your user can use it without sudo."
fi
