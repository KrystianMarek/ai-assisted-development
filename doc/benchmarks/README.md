# Benchmarks & E2E Verification

End-to-end test scenarios, benchmark results, and performance verification documents.

Each document either defines a **test scenario** (expected pipeline steps, commands, pass/fail criteria) or records a **benchmark run** (measured numbers from a specific date and configuration).

## Naming Convention

- `<component>-<test-type>.md` for test scenarios (e.g., `api-latency-e2e.md`)
- `YYYY-MM-DD-<description>.md` for dated benchmark runs (e.g., `2026-04-17-throughput.md`)

## Raw Artifacts vs. Committed Summaries

Keep bulky raw run artifacts (agent transcripts, container logs, profiling dumps, machine-readable trace directories such as `evals/runs/`) gitignored outside `doc/`. Commit only concise scenario specifications and dated benchmark scorecards here, and register every new page in [doc/index.md](../index.md) and [doc/log.md](../log.md).

## Index

| Document | Description | Status | Date |
|----------|-------------|--------|------|
| _none yet_ | — | — | — |

## Related

- Wiki hub: [Overview](../overview.md) · [Index](../index.md)
- [Implementation Plans](../plans/README.md)
- [Operational Runbooks](../runbooks/README.md)
- [System Architecture](../architecture/README.md)
