# Security hardening (#1191) vs the commit before it — 2026-12-05

Does the security hardening of nightBaker/fleans#1191 slow the engine down? It put every script,
condition and mapping expression behind `ExpressionSandbox` (a guard over the parsed tree, a
plain-values check after each script statement, a 16-slot gate around script execution), bounded the
external-task worker queue and set a gRPC message limit.

| | Fleans commit |
|---|---|
| `base` | `fa842f1` (the parent of #1191) |
| `new` | `9c81a96` (#1191 merged, review fixes included) |

#1192 (Compose bundle passwords, the PR this run was asked for) changes no engine code, so `new` is
also what #1192 runs.

## Summary

**No slowdown that this host can measure.** Every difference between the builds is smaller than the
spread between two rounds of the same build.

| | `base` | `new` |
|---|---:|---:|
| `linear-10` (10 script tasks) at 30 /s: p50, 3 rounds | 44, 45, 46 ms | 63, 46, 46 ms |
| `linear-10` at 45 /s: p50 | 54, 53, 57 ms | 78, 54, 41 ms |
| `linear-10` at 60 /s: p50 / p99 | 0.18 / 1.52, 0.09 / 1.14, 0.23 / 1.27 s | 0.37 / 3.77, 0.19 / 0.94, 0.10 / 0.68 s |
| `one-task` alone at 100 /s: p50, 4 rounds each | 172, 160, 166, 154 ms | 168, 163, 165, 166 ms |
| `one-task` alone at 150 /s offered: completed /s | 148.6, 150.0, 149.9, 147.4 | 149.3, 149.8, 149.4, 149.7 |
| `long-diverse`, 20 VUs, 100 ms polling: start → first wait, median | 1 169, 1 205 ms | 1 166, 1 256 ms |
| `long-diverse`, same runs: engine duration, median | 2 372, 2 467 ms | 2 366, 2 593 ms |
| Script executor alone, 1 caller: executions /s | 98 k, 108 k | 98 k, 97 k |
| Script executor alone, 512 concurrent callers: executions /s | 1.3 M | 0.7 M |
| Instances failed or with a wrong path, every scenario | 0 | 0 |
| Expressions refused by the sandbox, every scenario | — | 0 |

- **Scripts (`linear-10`).** Two of the three `new` rounds match `base` to the millisecond. The first
  `new` round (r1) was slower at every rate and in every scenario. In its `one-task` step at 50 /s
  Kafka and Postgres, whose images are identical in both builds, used about 30 % more CPU than in
  the `base` rounds for the same number of transactions: the host was slower, not the build.
- **External tasks (`one-task`).** Eight rounds on a fresh stack each, order new-base-base-new twice:
  parity at 100 /s and at 150 /s. In the three full rounds, where `one-task` ran right after the
  `linear-10` ladder, `new` completed fewer at 150 /s offered (107, 136, 128 vs 135, 138, 149). No
  code on that path does more work in `new`, and the isolated series does not reproduce it, so it is
  reported here as host drift, not as a finding. From about 18:00 UTC the host served 150 /s in full
  with either build; before that neither did.
- **Mixed process (`long-diverse`).** With the script's default polling the first stage looked 60 %
  slower on `new` in most rounds (about 2.1 s vs 1.3 s). That is an artifact: the stage really takes
  about 1.2 s, and the default back-off polls at 250, 625 and **1 187** ms, then at 2 031 ms. A few
  milliseconds either way decide which poll sees the result. With 100 ms polling the two builds differ
  by 2 % on average, less than the difference between the two rounds of one build.
- **The script gate is not a bottleneck.** In isolation the executor does about 100 000 executions/s
  from one caller on both builds; under heavy concurrency the 16-slot gate halves its peak, to
  700 000 /s. The engine runs a few hundred scripts per second at its ceiling.

## Setup

**Host:** cloud VM, Intel Xeon @ 2.10 GHz, **4 vCPU**, 15 GiB RAM, Linux 6.18, Docker 29.9, k6 v1.4.2
on the same host. Shared hardware: rounds of one build differ by more than the builds do. Compare
`base` with `new`, not with other reports.

**Stack:** `tests/load/docker-compose.yml` of `9c81a96` for both builds (nginx → 2 × `fleans-api`,
3 × `fleans-core`, 1 × `fleans-worker`, 2 × `external-worker`, Citus coordinator + 2 workers,
Postgres + replica, Postgres ops, Kafka), `FLEANS_CITUS_IMAGE=citusdata/citus:12.1`. Images built
with `dotnet publish -c Release` on .NET 11.0 ([`scripts/build.sh`](scripts/build.sh)).

**Runs** (a fresh stack for every round):

1. Full rounds, order base, new, base, new, then new, base ([`scripts/run-round.sh`](scripts/run-round.sh)):
   `throughput-ceiling.sh` for `load-linear-10` at 30 / 45 / 60 / 75 starts/s (60 s pre-warm, 20 s
   warm-up + 60 s window per rate), the same for `load-one-task` at 50 / 100 / 150, then
   `long-diverse.js` with 40 VUs for 3 min. Result: [`full-rounds.txt`](full-rounds.txt).
2. `one-task` alone at 100 / 150, eight rounds ([`scripts/onetask-round.sh`](scripts/onetask-round.sh)):
   [`one-task-alone.txt`](one-task-alone.txt).
3. `long-diverse` alone, 40 VUs, default polling, four rounds: [`long-diverse-alone.txt`](long-diverse-alone.txt).
4. `long-diverse` alone, 20 VUs, `K6_POLL_INTERVAL_MS=100 K6_POLL_BACKOFF_CAP_MS=100`, four rounds:
   [`long-diverse-fine-polling.txt`](long-diverse-fine-polling.txt).
5. The script executor in a console program, same statement as `linear-10`
   ([`scripts/script-executor-bench.cs`](scripts/script-executor-bench.cs)).

`jslib.k6.io` is not reachable from this host, so `long-diverse.js` imported `uuidv4` and
`textSummary` from [`scripts/jslib-local.js`](scripts/jslib-local.js). The first `base` round has no
`long-diverse` result for that reason.

## Reading the `long-diverse` numbers of the default script

`ld_stage_to_approval` and everything that contains it (`ld_end_to_end`, `ld_engine_duration`,
instances completed per run) move in steps of the polling back-off, not with the engine. On this host
the first stage sits on the third poll's edge, so a run lands on about 1.3 s or about 2.1 s almost at
random: `base` had one round at 1.64 s, `new` one at 1.44 s. Use a fixed short polling interval when
two builds are compared with this scenario.
