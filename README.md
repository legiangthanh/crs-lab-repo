# CRS Lab Repository

Self-describing **lab definitions** for [Cyber Range Studio](https://github.com/legiangthanh/cyber-range-studio).
A controller started with `--lab-repo https://github.com/legiangthanh/crs-lab-repo` (or
`CRS_LAB_REPO=` in `/etc/default/crs`) pins this repo's remote HEAD commit, scans it, and
shows the labs under **Library → Browse repo**. **Download** copies a lab into the
controller's library; start runs from there. Labs compose vulnerable apps from the
[crs-app-repo](https://github.com/legiangthanh/crs-app-repo) module repository, so run the
controller with `--module-repo https://github.com/legiangthanh/crs-app-repo` too.

```
labs/<name>/<version>/lab.yaml   # an LDL LabTemplate with a metadata.about block
labs/<name>/<version>/...        # files the lab's setup steps reference (file:)
```

There is no index file: the controller scans `labs/<name>/<version>/lab.yaml` directly.
Check a lab before pushing with `crs lab validate labs/<name>/<version>/lab.yaml`.

## Categories

Each lab lists its categories in `metadata.about.categories` (for example
`[web, exploitation]`): lowercase slugs (`^[a-z0-9][a-z0-9-]{0,31}$`), at most 5, no
duplicates, and not `uncategorized` (reserved); anything else is `CATEGORY_INVALID`.
The Library (both tabs) filters and groups labs by them, and
`crs lab catalog --category web` filters the CLI listing. Suggested names: web, network,
exploitation, privilege-escalation, forensics, active-directory, malware, crypto, ics.

**Needs a CRS build with lab categories** (the `feat/lab-categories` change, after CRS
`main` 244a6c3). Older controllers parse lab definitions strictly and list every lab here
as invalid (`unknown field "categories"`), so upgrade every controller that reads this
repository before pulling this commit, and do not roll CRS back to an older build
while it is in use.

## Labs

| name | machines | what it teaches |
|---|---|---|
| `attack-range` | router, Kali, a VM and a container target on two segments | discovery across a router; command injection (CWE-78) on the VM, SQL injection (CWE-89) on the container |
| `class-range` | one target plus one Kali per student (`students` parameter, `countFrom`) | SQL injection (CWE-89) for a whole class on one segment |
| `dual-target` | 1 VM + 1 container | **all 5** modules on each machine: command injection (:8080), SQL injection (:8081), path traversal (:8082), insecure deserialization (:8083), SSRF (:8084) |
| `kali-desktop` | a Kali desktop VM (browser SPICE console) + 1 container | SQL injection (CWE-89) from a graphical Kali: Burp Suite, sqlmap |
| `web-cmdi` | 1 container | OS command injection (CWE-78) |

## Images

Pod images are image-registry references (`name:tag`). The controller pins each to a
digest at run start from its `--image-registry` (crs-imagesvc). These labs need:
`crs-router:latest`, `kali-attacker:latest`, `crs-vuln-vm:latest`, `crs-vuln-deb:latest`,
`crs-desktop-xfce:latest` and `kali-desktop:latest` (`sudo crs-bake-images --kali-desktop`;
its pods need `secureBoot: false` and `diskGiB` of at least 40), each baked with `crs-podagent` (see the CRS repo's
`scripts/` bakers) and pushed to the registry.

## Addresses

Every segment's gateway is `.1` (the network address and broadcast are reserved too); a
pod address there is rejected with `ADDR_RESERVED`. A router pod uses another address,
for example `.2` in `attack-range`.
