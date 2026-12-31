# Expression isolation (#1181, PR #1193) vs main — 2026-12-06

Does running C# scripts, conditions and mappings in `Fleans.ExpressionHost` child processes
(nightBaker/fleans#1193, issue #1181) slow the engine down? Every evaluation is now a pipe round
trip to a child process: a request with the variables as JSON, and the answer back.

| Label | Fleans commit |
|---|---|
| `base` | `769197e` (main) |
| `iso` | `243c35b` (first version of #1193: async round trip, `JObject` messages) |
| `iso2` | `iso` + streamed JSON messages (not committed alone) |
| `iso3` | `bb00604` (#1193 as pushed: streamed JSON + a dedicated thread per process) |

The stack is `tests/load/docker-compose.yml` on one 4-vCPU cloud VM: 3 core silos (1 GB), 1 worker
silo (512 MB), Citus, Kafka. The images are built with `scripts/build.sh` and start through the
apphost (`/app/Fleans.Api`) as user `app`, like the SDK-built images. Pool defaults throughout
(2 processes per silo, 128 MiB heap, 10 s timeout) except where `EXPR_PROCS` says otherwise.

## Summary

**#1193 as pushed (`iso3`) is as fast as main.** In four rounds in the order base, iso3, iso3, base,
every difference is smaller than the spread between two rounds of the same build. The first version
(`iso`) was not: it saturated `linear-10` at 75 instances/s.

| `linear-10` (10 script tasks per instance), p50 / p99 | `base` f1 | `iso3` f2 | `iso3` f3 | `base` f4 |
|---|---:|---:|---:|---:|
| 30 /s | 44 / 157 ms | 43 / 116 ms | 39 / 1 152 ms | 37 / 97 ms |
| 45 /s | 56 / 239 ms | 49 / 230 ms | 44 / 172 ms | 43 / 143 ms |
| 60 /s | 98 / 415 ms | 109 / 2 044 ms | 102 / 606 ms | 69 / 310 ms |
| 75 /s | 236 / 870 ms | 157 / 427 ms | 120 / 381 ms | 135 / 1 066 ms |
| 90 /s | 835 / 2 085 ms | 202 / 534 ms | 335 / 1 233 ms | 409 / 1 205 ms |

| `long-diverse`, 20 VUs, 100 ms polling, 3 min | `base` f1 | `iso3` f2 | `iso3` f3 | `base` f4 |
|---|---:|---:|---:|---:|
| Instances completed | 1 462 | 1 488 | 1 476 | 1 475 |
| End to end, median / p95 | 2 460 / 2 693 ms | 2 429 / 2 600 ms | 2 445 / 2 651 ms | 2 450 / 2 627 ms |
| Engine duration, median / p95 | 2 372 / 2 561 ms | 2 327 / 2 461 ms | 2 336 / 2 518 ms | 2 356 / 2 508 ms |
| Failed instances or wrong path | 0 | 0 | 0 | 0 |

- **Cost: CPU and memory of the silo that runs scripts.** The worker silo used 37–43 % of a core
  in `iso3` against 34–39 % in `base` at the same rate: the round trips cost about 5 points
  of a core at 900 evaluations/s. After the run, the worker container used ~340 MiB
  (`base`: 267–280 MiB), and core silos ~315 MiB (`base`: 277–307 MiB). That is the two idle
  host processes, ~30 MiB each.
- **No secrets in the children.** In every `iso*` round, `expression-hosts.txt` lists the
  environment variable names of each `Fleans.ExpressionHost` process. They are only the five
  `DOTNET_*` settings the pool sets. The silo next to them has `ConnectionStrings__*` and the
  rest.
- **Errors.** In every round of both builds, `fleans-worker` logs ~170–185 `DivideByZeroException`s.
  They come from `long-diverse`'s deliberate `risky` script, which feeds its error boundary. The
  exception type survives the process boundary.

## How the first version was fixed

| `linear-10`, p50 | 60 /s | 75 /s | 90 /s |
|---|---:|---:|---:|
| `base` (i1) | 101 ms | 129 ms | 217 ms |
| `iso` (i2), 2 processes | 155 ms | 7.8 s | 23 s |
| `iso` (p4), 4 processes | 115 ms | 246 ms | 7.9 s |
| `iso2` (q2), streamed JSON, 2 processes | 224 ms | 12.4 s | 47 s |
| `iso3` (r3q), + a thread per process, 2 processes | 146 ms | 329 ms | 2.6 s |

The worker silo's CPU stayed near half a core in every `iso*` run, so CPU was not the limit; the
pool was. A micro-benchmark (`scripts/ZzBench.cs`, a temporary MSTest) showed what one evaluation
costs:

| | `iso` | `iso3` |
|---|---:|---:|
| JSON for request + response, both sides | 157 µs | 46 µs |
| 2 processes, 16 concurrent callers, idle machine | 5 400 /s | 13 000 /s |

Two processes could do 5 400 evaluations/s on an idle machine but not 750/s in a loaded silo. Each
evaluation awaited its pipe reads on the silo's thread pool, so a process stayed taken until the
busy pool ran the continuation. Halving the JSON cost alone (`iso2`) did not help. In `iso3`, each
process has a dedicated thread with blocking pipe I/O, and the process is free as soon as its
answer is read. That also removed the gap at 75 and 90 /s (r3q was a single run, before the final
ABBA rounds).

## Files

- `all-rounds.txt`: every round, every rate (`scripts/aggiso.py`).
- `rounds/<round>-<label>/`: `linear-10` summary and CPU per rate, `long-diverse` k6 summary,
  `docker stats` after the run, child environment names, error-line counts, image id.
  `base` rounds have no child processes; i1/i2 are the first pass, stopped after two rounds.
- `scripts/`: round scripts (`iso-round2.sh` with `overrides/expr-procs.yml` for `EXPR_PROCS`),
  image build, aggregation, micro-benchmark.
