#!/usr/bin/env bash
# Checks that this machine can run the project. Exit code 1 if something is missing.
set -u

MIN_DISK_GB=10
MIN_RAM_MB=3500
fail=0
ok()   { printf '  [ OK ]     %s\n' "$*"; }
miss() { printf '  [MISSING]  %s\n' "$*"; fail=1; }
warn() { printf '  [WARN]     %s\n' "$*"; }

echo "== System"
# shellcheck source=/dev/null
echo "  $(. /etc/os-release && echo "$PRETTY_NAME"), kernel $(uname -r)"
cpus=$(nproc)
ram=$(free -m | awk '/^Mem:/{print $2}')
disk=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc '0-9')

if [ "$cpus" -ge 2 ]; then ok "CPU cores: $cpus"; else miss "CPU cores: $cpus (need >= 2)"; fi
if [ "$ram" -ge "$MIN_RAM_MB" ]; then
  ok "RAM visible: ${ram} MB"
else
  miss "RAM visible: ${ram} MB (need >= ${MIN_RAM_MB} MB; raise it in .wslconfig)"
fi
if [ "$disk" -ge "$MIN_DISK_GB" ]; then
  ok "Free disk (Linux side): ${disk} GB"
else
  miss "Free disk (Linux side): ${disk} GB (need >= ${MIN_DISK_GB} GB)"
fi

# In WSL, 'df' shows the size of the virtual disk, not the real free space on Windows.
if grep -qi microsoft /proc/version 2>/dev/null && [ -d /mnt/c ]; then
  cfree=$(df -BG --output=avail /mnt/c | tail -1 | tr -dc '0-9')
  if [ "$cfree" -ge "$MIN_DISK_GB" ]; then
    ok "Free disk (Windows C:): ${cfree} GB"
  else
    miss "Free disk (Windows C:): ${cfree} GB (need >= ${MIN_DISK_GB} GB)"
  fi
fi

if [ "$(ps -p 1 -o comm= | tr -d ' ')" = "systemd" ]; then
  ok "systemd is PID 1"
else
  warn "systemd is not PID 1 (Docker will need 'sudo service docker start')"
fi

echo "== Tools"
for t in git curl openssl docker kubectl minikube gh; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t"; else miss "$t"; fi
done

if command -v docker >/dev/null 2>&1; then
  if docker info >/dev/null 2>&1; then
    ok "docker daemon reachable"
  else
    miss "docker daemon not reachable (not started, or your user is not in the 'docker' group)"
  fi
fi

echo "== Database"
echo "  PostgreSQL runs INSIDE the cluster, so no local installation is needed."
if command -v psql >/dev/null 2>&1; then
  echo "  (local psql client found: $(psql --version))"
fi

echo "== Ports"
if ss -tln 2>/dev/null | grep -q ':8080 '; then
  warn "port 8080 is busy; use another local port in the port-forward command"
else
  ok "port 8080 is free (used to open the site)"
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "Everything is in place."
else
  echo "Something is missing. Run: ./scripts/install-tools.sh   (then re-run this check)"
fi
exit "$fail"
