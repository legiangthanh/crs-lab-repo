# Class range — one attacker per student

A small lab that shows **lab parameters** and **`countFrom`**. One sealed segment
holds a SQL-injection target (`web-sqli`) and one Kali attacker per student. The
number of students is a run parameter, so one lab definition serves a class of
any size (1 to 12).

```
  class 10.92.0.0/24 (egress-denied)
  ┌──────────────────────┐   ┌─────────┐ ┌─────────┐       ┌─────────┐
  │ web-sqli  :8081       │   │ kali-01 │ │ kali-02 │  …    │ kali-NN │
  │ 10.92.0.10 (container)│   │ (auto)  │ │ (auto)  │       │ (auto)  │
  └──────────────────────┘   └─────────┘ └─────────┘       └─────────┘
```

## Parameters

| Name | Type | Default | Meaning |
|---|---|---|---|
| `students` | integer, 1..12 | 1 | Number of Kali pods; the `kali` pod has `countFrom: students` |
| `banner` | string | `Welcome to the class range` | Login text written to each attacker's `/etc/motd` |

`countFrom: students` stamps the `kali` pod into `kali-01` … `kali-NN` (two-digit
suffix). Each copy gets the pod's setup and an automatic address; a counted pod
cannot set a static address. In strings, `{{params.banner}}` is the parameter's
value and `{{count.index}}` is the copy number (1, 2, …). In a setup script a
placeholder becomes exactly one shell word (single-quoted when needed), so write it
outside quotes: a banner such as `It's week 3` or `'; rm -rf /; '` is printed as
text, never run. A placeholder inside quotes, after a backslash, in `$(…)` or in a
heredoc is refused (`PARAM_PLACEHOLDER_QUOTED`). Values cannot contain newlines or
other control characters. With the defaults the
lab is one target and one attacker (`kali-01`).

## Prerequisites

The images `crs-vuln-deb:latest` and `kali-attacker:latest` in the image registry
and the `sqli-login` module in the module repository, as for
[`examples/attack-range`](../attack-range/README.md) (its `scripts/bake-images.sh`
bakes both images).

## Run it

```bash
crs lab add examples/class-range/lab.yaml
crs lab show class-range                  # source, then the parameter table
crs run plan class-range --param students=4
crs run start class-range --param students=4 --param banner='Week 3' --wait
crs run status class-range-1              # header: params: banner=Week 3 students=4
```

Sizes of single copies can still be overridden by their stamped names, e.g.
`--pod-size kali-02=2:2048`. In the web UI, **Library → class-range → Start run**
shows a **Parameters** section: changing `students` re-plans and the map and size
table show the new copies. Admission counts every copy (each Kali pod is 1 GiB).

Values are fixed for the life of a run: to change the class size, start a new
run.
