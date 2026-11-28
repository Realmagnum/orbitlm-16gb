# Results index

- [Speed](speed.md) — decode, TTFT, cold prefill ladders.
- [Context ceiling](context.md) — KV cost per token, maxima per quant/KV, yarn verification.
- [MATH-500](math500.md) — 50 stratified problems, two budgets, per-level accuracy, token cost.
- [Russian](russian.md) — 8 tasks with samples and observations.
- [CPU profile](cpu.md) — prefill, decode, RAM with no GPU.
- [summary.json](summary.json) — machine-readable aggregates.
- `raw/` — per-case JSON (`pred`, `gold`, tokens, finish reason) and engine logs.

Planned pages (see [BACKLOG.md](../BACKLOG.md)): `peer-models.md`, `prefill-chunk.md`,
`kv-formats.md`, `concurrency.md`.

Charts: `assets/math500-accuracy.svg`, `assets/tokens-per-solved.svg`.
