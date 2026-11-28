# Project backlog

Plan as of 2026-11-28. Rationale and merged review: [docs/IMPROVEMENTS.md](docs/IMPROVEMENTS.md).

Status flow: `todo` → `ready` → `running` → `done`. A blocked card states the reason and resumes only
after it is cleared. Priorities: **P0** unlocks other work or the project's core claim, **P1** is a
measured performance/capacity gain, **P2** is a candidate gain that must be proven, **P3** is optional
research. `done` means the work and evidence are published, not that a PR was merged elsewhere.

| ID | Title | Priority | Status | Depends on |
| --- | --- | --- | --- | --- |
| ORB-001 | Expand the MATH-500 sample and make the result statistical | P0 | ready | — |
| ORB-002 | Compare against models of similar size on the same harness | P0 | ready | ORB-001 |
| ORB-003 | Publish a one-command reproducible benchmark kit | P0 | todo | ORB-001, ORB-002 |
| ORB-004 | Chunked prefill and calibrated chunk for the Ouro build | P1 | ready | — |
| ORB-005 | KV format matrix with reasoning, not just needle, validation | P1 | ready | — |
| ORB-006 | Accuracy/cost curve over output budget and thinking cap | P1 | ready | ORB-001 |
| ORB-007 | Revisit speculative decoding with per-task n-gram drafts | P2 | todo | ORB-004 |
| ORB-008 | Multi-client capacity test at 32K | P2 | todo | ORB-005 |
| ORB-009 | Common telemetry and teacher-forced parity gate | P2 | todo | — |
| ORB-010 | Evaluate alternative engines, including an Ouro port | P3 | todo | ORB-003 |

---

## ORB-001 — Expand the MATH-500 sample and make the result statistical

**Priority:** P0 · **Status:** ready · **Owner:** unassigned

**Goal.** Replace the 50-problem result (±11 pp at 0.8 accuracy) with a sample whose intervals can
separate FP8, Q8_0 and Q4_K_M, and with a grader that matches the official checker.

**Why first.** Both reviews agree this is the limiting factor. Without it, the headline "best
accuracy" is not defensible and the project cannot serve as a reference.

**Steps.**

1. Add `scripts/math500.py --seed` and repeat the current 50-problem set 3 times with different
   seeds to measure run-to-run noise; store each run in `results/raw/`.
2. Run a stratified 200-problem subset for the two headline variants (vLLM FP8 4 passes, llama.cpp
   Q8_0), then for Q4_K_M and the 3-pass variant if time allows. Full 500 only for the final headline
   configuration. Cost estimate: 50 @8k took ~1.5 h for vLLM FP8, so ~6 h for 200 and ~15 h for
   500 per variant.
3. Pin GPU clocks, record driver/build and VRAM before and after each variant.
4. Add the official MATH-500 `math_verify` checker alongside our normaliser; keep both numbers in
   `results/summary.json` (`accuracy` / `accuracy_regraded` / `accuracy_official`).
5. Report Wilson or bootstrap 95 % intervals per variant and for the pairwise differences.

**Acceptance.** `results/math500.md` and `summary.json` contain n, raw/normalised/official accuracy,
intervals, truncation counts and tokens-per-solved for ≥200 problems; a written verdict on which
variants are statistically separated; per-case JSON committed under `results/raw/`.

---

## ORB-002 — Compare against models of similar size on the same harness

**Priority:** P0 · **Status:** ready · **Depends on:** ORB-001

**Goal.** Answer whether 68–74 % is good for a ~1.8B model by testing peer models under identical
prompts, budgets and engines.

**Why first.** The external review's second point. A single-family result has no community value as
a reference until the peer group is on the same table.

**Steps.**

1. Fix the candidate list and confirm GGUF/serving availability: Qwen3.5-2B, Qwen2.5-1.5B-Instruct,
   Llama-3.2-1B-Instruct, DeepSeek-R1-Distill-Qwen-1.5B, SmolLM2-1.7B (or replacements if a file is
   unavailable). The first three already have Q4_K_M CPU numbers in `benchmark-small-llm`, which is
   a starting point, not a comparison.
2. Use the same stratified subset, seed, 8192-token budget and grader as ORB-001. Serve peers with
   vLLM FP8 where supported and GGUF Q8_0 / Q4_K_M otherwise; write the exact flags next to each row.
3. Record accuracy, tokens-per-solved, decode tok/s, TTFT, cold prefill at 4k/8k and VRAM at 32K.
4. Publish `results/peer-models.md` and `results/raw/peer-*.json`; add a chart next to the existing
   `math500-accuracy.svg`.

**Acceptance.** A table with ≥4 peer models, every row reproducible from a script and exact engine
flags, plus a one-paragraph conclusion on where OrbitLM sits among them.

---

## ORB-003 — Publish a one-command reproducible benchmark kit

**Priority:** P0 · **Status:** todo · **Depends on:** ORB-001, ORB-002

**Goal.** Let someone outside this machine reproduce the headline table with one command.

**Steps.** Freeze the prompt file and token IDs, seeds, budgets, chat template and sampling flags;
add `scripts/run-all.sh` that iterates the serve scripts and measurement scripts; publish checksums
of the GGUF files (already in `models/MODELS.md`) and the exact llama.cpp commit and vLLM version;
write a short "expected numbers with tolerance" section.

**Acceptance.** A fresh clone plus the two released GGUFs reproduces the main table within the
published intervals; `docs/reproduction.md` updated with the new command and a machine-profile note.

---

## ORB-004 — Chunked prefill and calibrated chunk for the Ouro build

**Priority:** P1 · **Status:** ready

**Goal.** Remove the 4× cold-prefill collapse: llama.cpp 2 486 tok/s @8k → 577 @30k.

**Steps.** Add a prefill chunk flag to the Ouro fork / `scripts/serve-llamacpp.sh`; sweep 256, 512,
1024, 2048, 4096 at prompt depths 128/512/2048 and 8k/16k/30k; score candidates by
`sqrt(prefill_ratio × decode_ratio)` and require >2 % over the current default to adopt one; check
VRAM at each chunk and keep the auto-halve-on-OOM behaviour.

**Acceptance.** `results/prefill-chunk.md` with the ladder for each chunk, the chosen default and its
provenance; no >2× degradation from 8k to 30k; greedy output unchanged at near-ties or the change is
documented.

---

## ORB-005 — KV format matrix with reasoning, not just needle, validation

**Priority:** P1 · **Status:** ready

**Goal.** Choose a KV format by quality and capacity together; make 40–44K usable or mark it unsafe.

**Steps.** Measure q8/q8, q8/q4, mixed K/V and a 4-bit TurboQuant-like cache; keep the KV/token and
VRAM slope from `results/context.md`; add a reasoning probe (short multi-step problem whose answer
depends on a fact at 50 % depth) at 32K, 41 984 and 44 032; compare top-1/KLD against the q8 baseline
on fixed teacher-forced text.

**Acceptance.** `results/kv-formats.md` with capacity, speed, needle and reasoning results per
format, and an explicit "safe / experimental" verdict per profile.

---

## ORB-006 — Accuracy/cost curve over output budget and thinking cap

**Priority:** P1 · **Status:** ready · **Depends on:** ORB-001

**Goal.** Replace the two stepped budgets with an optimised budget and fewer truncations.

**Steps.** Run 4 096 / 6 144 / 8 192 / 12 288 on the expanded subset; record truncation rate and
tokens-per-solved; if the chat template allows, force the end of the thinking block after a cap and
measure again.

**Acceptance.** A curve in `results/math500.md`, a recommended budget per variant, and truncation
below 10 % at that budget without a tokens-per-solved regression.

---

## ORB-007 — Revisit speculative decoding with per-task n-gram drafts

**Priority:** P2 · **Status:** todo · **Depends on:** ORB-004

**Goal.** Supersede the single negative result (1-pass self-draft 29.7 vs 42.0 tok/s, did not fit at
16K) with per-task evidence.

**Steps.** Try suffix/n-gram drafts separately on prose, coding and structured/quoting corpora; keep
the draft acceptance rate; check that drafts fit at 16K and 32K; do not train an MTP head in this task.

**Acceptance.** ≥15 % decode gain on at least one corpus with unchanged greedy tokens on teacher-forced
comparison, or a documented negative result with the reason.

---

## ORB-008 — Multi-client capacity test at 32K

**Priority:** P2 · **Status:** todo · **Depends on:** ORB-005

**Goal.** Fill the "concurrency not tested" gap in `docs/limitations.md`.

**Steps.** Serve 1, 2 and 4 simultaneous clients at 32K with q8/q8 and q8/q4 KV; record TTFT, decode
per client and total, VRAM and OOM behaviour; derive slots-per-format.

**Acceptance.** `results/concurrency.md` with a table and a documented maximum client count per KV
format on this card.

---

## ORB-009 — Common telemetry and teacher-forced parity gate

**Priority:** P2 · **Status:** ready

**Goal.** Make speed and quality comparisons automatic and reusable.

**Steps.** Collect tok/s, prefill tok/s, prompt-cache hits, accepted drafts and GPU telemetry through
the existing `opencode-llama-swap-stats` plugin contract; add a teacher-forced top-1 / KLD / PPL check
between engine builds and quants; turn both into a pre-change check.

**Acceptance.** A script that produces a parity report from raw logs, plus a one-paragraph rule in
`docs/methodology.md` describing when a configuration change is accepted.

---

## ORB-010 — Evaluate alternative engines, including an Ouro port

**Priority:** P3 · **Status:** todo · **Depends on:** ORB-003

**Goal.** Know whether a different inference engine is worth the porting cost.

**Steps.** Track upstream Ouro support in llama.cpp and alternative engines; note that RustingStrata
supports looped Inkling 2 and SenseNova-Loop but not Ouro, so an experiment requires a new
architecture path; estimate the work before starting.

**Acceptance.** A decision note with the porting estimate and a measured comparison if support
appears; no premature migration of the published tables.
