# CRS Lab Repository

Self-describing **lab definitions** for [Cyber Range Studio](https://github.com/legiangthanh/cyber-range-studio),
the lab marketplace a controller fetches over HTTP (`--lab-repo <url>@<revision>`)
and shows in its catalog. Labs compose vuln modules from the
[crs-app-repo](https://github.com/legiangthanh/crs-app-repo) module repository.

```
labs/<name>/<version>/lab.yaml   # an LDL LabTemplate with an `about` block
index.json                       # generated catalog (do not hand-edit)
```

Regenerate the index after adding a lab (from the CRS repo):
`go run ./scripts/gen-lab-index <path>` or `make lab-index DIR=<path>`.

## Labs

| name | machines | teaches | modules |
|---|---|---|---|
| `dual-target` | 1 VM + 1 container | SQL injection (CWE-89) + command injection (CWE-78) | `sqli-login`, `cmd-injection` |

Deploy it with both a `--lab-repo` (this repo) and a `--module-repo` /
`--module-index` (crs-app-repo) configured; the base image aliases
(`local:crs-desktop-xfce`, `local:crs-podagent-deb`) must exist on the node.
