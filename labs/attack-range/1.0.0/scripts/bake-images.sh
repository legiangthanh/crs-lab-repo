#!/bin/bash
# Bake the custom images the attack-range lab needs and push them to the CRS
# image registry. Each carries the crs-podagent systemd service (built by
# scripts/bake-podagent-image.sh):
#   crs-vuln-deb:latest   debian/12 container + python3 + crs-podagent
#   crs-vuln-vm:latest    debian/12 VM        + python3 + crs-podagent
#   crs-router:latest     debian/12 container + crs-podagent (the router pod)
#   kali-attacker:latest  Kali container + curl/sqlmap/commix/nmap + crs-podagent
#
# crs-podagent is a long-running service: the node agent pushes each pod's setup
# and modules to it on :8099 (setup re-runs every boot; modules install once).
#
# The builds run on an Incus host (incus reachable; Go available to build
# crs-podagent and crs); their bases (images:debian/12, images:kali/current) are
# Incus sources on that build host. Each published image is pushed to the
# registry as <alias>:latest; the local copy is kept (a node agent on this host
# adopts it into its cache instead of downloading the same bytes).
# Usage:  CRS_IMAGE_REGISTRY=http://<registry-host>:8095 CRS_SRC=/path/to/cyber-range-studio bash bake-images.sh
set -euo pipefail

[ -n "${CRS_IMAGE_REGISTRY:-}" ] || { echo "set CRS_IMAGE_REGISTRY to the registry URL (crs-imagesvc), e.g. http://127.0.0.1:8095" >&2; exit 2; }

CRS_SRC="${CRS_SRC:-$(cd "$(dirname "$0")/../../.." && pwd)}"
export CRS_SRC
BAKE="$CRS_SRC/scripts/bake-podagent-image.sh"

# Build crs-podagent (host arch) and the crs CLI (for the pushes) once and
# reuse them for every image.
export PATH="$PATH:/usr/local/go/bin:/snap/bin"
BUILD="$(mktemp -d)"; trap 'rm -rf "$BUILD"' EXIT
if [ -z "${CRS_PODAGENT_BIN:-}" ]; then
  CRS_PODAGENT_BIN="$BUILD/crs-podagent"
  ( cd "$CRS_SRC" && CGO_ENABLED=0 GOOS=linux go build -o "$CRS_PODAGENT_BIN" ./cmd/crs-podagent )
fi
if [ -z "${CRS_BIN:-}" ]; then
  CRS_BIN="$BUILD/crs"
  ( cd "$CRS_SRC" && CGO_ENABLED=0 go build -o "$CRS_BIN" ./cmd/crs )
fi
export CRS_PODAGENT_BIN CRS_BIN

bash "$BAKE" images:debian/12 crs-vuln-deb --push crs-vuln-deb:latest
bash "$BAKE" images:debian/12 crs-vuln-vm --vm --push crs-vuln-vm:latest
BAKE_PACKAGES="" bash "$BAKE" images:debian/12 crs-router --push crs-router:latest
BAKE_PACKAGES="--no-install-recommends sqlmap commix nmap netcat-traditional curl wget python3 iproute2 iputils-ping" \
  bash "$BAKE" images:kali/current kali-attacker --push kali-attacker:latest

echo "### done (registry $CRS_IMAGE_REGISTRY):"
for img in crs-vuln-deb crs-vuln-vm crs-router kali-attacker; do
  "$CRS_BIN" image --registry "$CRS_IMAGE_REGISTRY" list "$img"
done
