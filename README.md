# Fleans load-test results

Reports from load runs of [Fleans](https://github.com/nightBaker/fleans). The stack, the k6 / Locust
scripts and the overrides live in [`tests/load/`](https://github.com/nightBaker/fleans/tree/main/tests/load)
of the Fleans repo; this repo keeps only what the runs produced. Every report names the Fleans commit it
measured. `#NNN` references are issues and PRs in `nightBaker/fleans`.

| Run | What it measures |
|---|---|
| [`pr1191-security-hardening-2026-12-05/`](pr1191-security-hardening-2026-12-05/report.md) | The security hardening of #1191 (expression sandbox, script gate, bounded worker queue) vs its parent (4-vCPU VM): `linear-10` / `one-task` ladders, `long-diverse` with fine polling, script-executor micro-benchmark |
| [`pr1193-expression-isolation-2026-12-06/`](pr1193-expression-isolation-2026-12-06/report.md) | C# expressions in isolated child processes (#1181, nightBaker/fleans#1193) vs main (4-vCPU VM): `linear-10` ladder and `long-diverse` with fine polling in ABBA rounds, how the first version's saturation was found and fixed, pool micro-benchmark |
| [`pr1132-custom-task-claim-2026-11-27/`](pr1132-custom-task-claim-2026-11-27/report.md) | The durable custom-task claim of #1132 vs `main` (4-vCPU VM): `one-task` / `linear-10` ladders, `long-diverse`, journal writes per instance |
| [`timers-1m-bounded-2026-11-19/`](timers-1m-bounded-2026-11-19/report.md) | `timers-1m` with bounded timer delivery (#1066, 4-vCPU VM): 60 000 due within one minute, `main` vs `Fleans:Timers:DeliveryConcurrency` 32 / 64 / 128, and 10 000 under capacity |
| [`dotnet11-vs-dotnet10-2026-11-13/`](dotnet11-vs-dotnet10-2026-11-13/report.md) | Same code and stack on .NET 10.0.15 vs .NET 11.0.0 (4-vCPU VM): `linear-10` / `one-task` ladders, `long-diverse`, memory, startup |
| [`timers-1m-2026-11-12/`](timers-1m-2026-11-12/report.md) | `timers-1m` (#886) on `main` with Postgres reminders: 10 000 timers per minute pass, 60 000 take a Core silo down, a requested million (829 486 armed) fires none. Measured before the fix of #1066 (v0.15.0) |
| [`target-arch-2026-10-24/`](target-arch-2026-10-24/report.md) | Road to 1.0.0 target architecture on a laptop: throughput ceilings, overload and admission control, timers, resource estimate vs Zeebe; scaling matrix in [`scaling-2026-10-24/`](scaling-2026-10-24) |
| [`local-2026-10-23/`](local-2026-10-23/report.md) | `main` before vs after the first Road-to-1.0 PRs (#888–#898): `long-diverse`, `linear-saturation`, `timers` |
| [`azure-2026-04-29/`](azure-2026-04-29/report.md) | Azure Container Apps + Azure Load Testing baseline |
| [`local/`](local/report.md) | First local Docker Compose baseline — 4 scenarios, bottleneck report |
| [`cloud/`](cloud/report.md) | Cloud validation template (phase 3) |

## Adding a run

1. Run from `tests/load` in a Fleans checkout; the scripts write to `tests/load/results/<run>/`
   (git-ignored there).
2. Copy the run directory here as `<name>-<YYYY-MM-DD>/` with a `report.md`: hardware, the Fleans
   commit, the commands, the tables.
3. Commit `<process>-summary.txt`, `capacity.md` and small text summaries. Leave out the per-rate
   `<process>-<rate>.*.txt` files. Commit k6 CSVs gzipped (`gzip -9`, ~40× smaller) — GitHub rejects
   files over 100 MB.
4. Add a row above; if the run changes the published numbers, update the Fleans website page
   `reference/load-testing.md` in a Fleans PR.
