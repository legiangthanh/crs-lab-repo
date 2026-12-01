#!/bin/bash
# Bake the three custom Incus images the attack-range lab needs:
#   local:crs-vuln-deb   debian/12 container + python3 + crs-podagent (+ boot unit)
#   local:crs-vuln-vm    debian/12 VM        + python3 + crs-podagent (+ boot unit)
#   local:kali-attacker  Kali container + curl/sqlmap/commix/nmap
#
# The crs-podagent is the per-pod content-provisioning agent: baked into the base
# image, it runs once at boot, fetches the pod's resolved modules from the
# provisioning service and installs them. It is built from the CRS source tree.
#
# Run on the Incus host (incus reachable; Go available).
# Usage:  CRS_SRC=/path/to/cyber-range-studio bash bake-images.sh
set -euo pipefail

CRS_SRC="${CRS_SRC:?set CRS_SRC to a cyber-range-studio checkout (to build crs-podagent)}"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export PATH="$PATH:/usr/local/go/bin:/snap/bin"

echo "### building crs-podagent from $CRS_SRC"
( cd "$CRS_SRC" && CGO_ENABLED=0 go build -o "$WORK/crs-podagent" ./cmd/crs-podagent )

cat > "$WORK/crs-podagent.service" <<'UNIT'
[Unit]
Description=CRS pod content-provisioning agent (one-shot)
After=network-online.target
Wants=network-online.target
[Service]
Type=oneshot
RemainAfterExit=yes
# Retry ~2min to survive the node opening the provisioning channel after boot;
# always exit 0 so a pod with no modules does not fail its boot.
ExecStart=/bin/sh -c 'for i in $(seq 1 40); do /usr/local/bin/crs-podagent && exit 0; sleep 3; done; exit 0'
[Install]
WantedBy=multi-user.target
UNIT

# bake_target <alias> <launch-args...>   (adds python3 + crs-podagent + unit)
bake_target() {
  local alias="$1"; shift
  local tmp="tmp-bake-$alias"
  incus delete -f "$tmp" 2>/dev/null || true
  echo "### baking $alias ($*)"
  incus launch "$@" "$tmp"
  for i in $(seq 1 45); do incus exec "$tmp" -- true 2>/dev/null && break; sleep 4; done
  incus exec "$tmp" -- sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -q && apt-get install -y -q python3 curl'
  incus file push "$WORK/crs-podagent" "$tmp"/usr/local/bin/crs-podagent --mode 0755
  incus file push "$WORK/crs-podagent.service" "$tmp"/etc/systemd/system/crs-podagent.service
  incus exec "$tmp" -- systemctl enable crs-podagent.service
  incus stop "$tmp"
  incus image alias delete "$alias" 2>/dev/null || true
  incus publish "$tmp" --alias "$alias"
  incus delete -f "$tmp"
}

bake_target crs-vuln-deb images:debian/12
bake_target crs-vuln-vm  images:debian/12 --vm

echo "### baking kali-attacker (Kali container + tools)"
incus delete -f tmp-bake-kali 2>/dev/null || true
incus launch images:kali/current tmp-bake-kali
for i in $(seq 1 45); do incus exec tmp-bake-kali -- true 2>/dev/null && break; sleep 4; done
incus exec tmp-bake-kali -- sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -q && apt-get install -y -q --no-install-recommends sqlmap commix nmap netcat-traditional curl wget python3 iproute2 iputils-ping'
incus stop tmp-bake-kali
incus image alias delete kali-attacker 2>/dev/null || true
incus publish tmp-bake-kali --alias kali-attacker
incus delete -f tmp-bake-kali

echo "### done:"
incus image list -c l,t -f csv | grep -iE 'crs-vuln|kali-attacker'
