#!/bin/bash
# Deploy the attack-range lab with CIDRs chosen dynamically to avoid the host's
# real networks (so the two isolated segments never collide with the LAN or
# other Incus bridges). Generates a lab from lab.yaml's topology with the chosen
# ranges and all routes derived from them, then submits it to a running crs
# controller.
#
# Prereqs:
#   - the image registry running (crs-imagesvc) and the images baked and pushed
#     to it (see bake-images.sh): crs-vuln-deb:latest, crs-vuln-vm:latest,
#     crs-router:latest, kali-attacker:latest (each carries crs-podagent)
#   - a controller started with the registry and the vuln module repo, e.g.:
#       sudo crs up --listen 127.0.0.1:8090 --provider incus \
#         --data-dir ~/crs-data \
#         --image-registry http://127.0.0.1:8095 \
#         --module-repo   https://github.com/legiangthanh/crs-app-repo
#
# Usage:  CRS_URL=http://127.0.0.1:8090 bash deploy.sh
set -euo pipefail
exec </dev/null
URL="${CRS_URL:-http://127.0.0.1:8090}"
NAME="${LAB_NAME:-attack-range}"
OUT="${LAB_OUT:-/tmp/attack-range.generated.yaml}"

# --- pick two free 10.A.0.0/24 ranges not overlapping the host's networks ---
USED="$( { ip -o -4 addr show 2>/dev/null | grep -oE '10\.[0-9]+\.';
           incus network list -c n -f csv 2>/dev/null | while read -r n; do
             incus network get "$n" ipv4.address 2>/dev/null; done | grep -oE '10\.[0-9]+\.'; } | sort -u )"
pickfree() { for a in $(seq 200 250); do echo "$USED" | grep -q "^10\.$a\.$" && continue; [ "$a" = "${1:-}" ] && continue; echo "$a"; return; done; }
A="$(pickfree '')"; B="$(pickfree "$A")"
ATT="10.$A.0"; TGT="10.$B.0"
echo ">>> attacker=${ATT}.0/24  targets=${TGT}.0/24  (router ${ATT}.2 / ${TGT}.2)"

cat > "$OUT" <<YAML
apiVersion: cyberrange.io/v1alpha1
kind: LabTemplate
metadata: {name: ${NAME}, version: 1.0.0, about: {description: "Kali attacker exploits a vulnerable VM (cmd injection) and a vulnerable container (SQLi) across a router.", objective: "Exploit CWE-78 (on a VM) and CWE-89 (on a container) from Kali.", difficulty: medium}}
spec:
  requirements: {arch: x86-64, minMemoryMiB: 3072}
  limits: {maxPods: 4, maxMemoryMiB: 8192, maxVCPU: 12, maxDiskGiB: 100}
  networks:
    - {name: attacker, cidr: ${ATT}.0/24, egressDenied: true}
    - {name: targets,  cidr: ${TGT}.0/24, egressDenied: true}
  pods:
    - {name: router, kind: container, image: "crs-router:latest", vcpu: 1, memoryMiB: 256, diskGiB: 8, forwarding: true, nics: [{network: attacker, address: ${ATT}.2}, {network: targets, address: ${TGT}.2}], setup: [{run: "ip addr replace ${TGT}.2/24 dev eth1; ip link set eth1 up; sysctl -w net.ipv4.ip_forward=1"}]}
    - {name: kali, kind: container, image: "kali-attacker:latest", vcpu: 2, memoryMiB: 1024, diskGiB: 12, nics: [{network: attacker, address: ${ATT}.10}], setup: [{run: "ip route replace ${TGT}.0/24 via ${ATT}.2"}]}
    - {name: web-cmdi, kind: vm, image: "crs-vuln-vm:latest", vcpu: 2, memoryMiB: 1024, diskGiB: 12, nics: [{network: targets, address: ${TGT}.11}], modules: [{id: cmd-injection, version: "1.0.0"}], setup: [{run: "ip route replace ${ATT}.0/24 via ${TGT}.2"}]}
    - {name: web-sqli, kind: container, image: "crs-vuln-deb:latest", vcpu: 1, memoryMiB: 512, diskGiB: 8, nics: [{network: targets, address: ${TGT}.12}], modules: [{id: sqli-login, version: "1.0.0"}], setup: [{run: "ip route replace ${ATT}.0/24 via ${TGT}.2"}]}
YAML

echo ">>> submitting $OUT to $URL"
crs run destroy "$NAME" --yes --controller "$URL" >/dev/null 2>&1 || true
sleep 6
crs run start --file "$OUT" --name "$NAME" --controller "$URL"
echo ">>> deployed. Watch with:  crs run status $NAME --controller $URL"
echo ">>> attacker Kali shell:   incus exec \$(incus list -c n -f csv | grep -- -kali) -- bash"
echo ">>> targets: ${TGT}.11:8080 (cmd injection, VM)   ${TGT}.12:8081 (SQLi, container)"
