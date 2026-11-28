# Improvements: merged review (2026-11-28)

This document merges two reviews of the OrbitLM-1.8B work:

1. **Internal audit** — the measurements in `results/`, the scripts, and a comparison with the
   techniques in [RustingStrata](https://github.com/RustingStudio/RustingStrata) (pure-Rust GGUF
   inference engine; calibration, quantized KV, chunked prefill, speculative decoding, batched
   serving).
2. **External review** (provided by the project owner, quoted verbatim):

   > Что можно улучшить в первую очередь: расширить выборку MATH-500 и добавить сравнение с другими
   > моделями схожего размера. Если авторы сделают это, проект может стать небольшим, но весомым
   > ориентиром для сообщества.

Both reviews converge on the same first priority. The task list is in [BACKLOG.md](../BACKLOG.md).

---

## What the current results already establish

| Finding | Evidence |
| --- | --- |
| The fourth pass matters more than weight precision | FP8 with 3 passes: 64.0 % @8k; Q8_0 with 4 passes: 68.0 % @8k |
| The output budget, not the quant, explains most of the Q4 gap | Q4_K_M: 44 % @4096 with 28 truncations → 62 % @8192 with 11 |
| Best accuracy on this card | vLLM FP8, 4 passes, 26 624 ctx: 74.0 % raw / 78 % normalised |
| Best cost per solved problem | llama.cpp Q8_0: 2 956 completion tokens per solved problem |
| KV, not weights, sets the context ceiling | 417 KiB/token (q8) vs 321 KiB/token (q4) for a 1.1–1.9 GB model; 32 768 native → 44 032 with yarn |
| Fastest decode | Q4_K_M GGUF: 57.4 tok/s |
| CPU-only is viable | Q4_K_M: 9.53 tok/s decode, 11.47 GiB RAM at 32K |

The decision-oriented methodology (one variable at a time, capacity demonstrated with a needle
probe, cold vs cached prefill labelled, token cost recorded next to accuracy) is the strongest part
of the repository and should be preserved.

## Where the reviews agree: the sample and the peer group

The external review is correct about the weakest link. With 50 problems, the 95 % interval at 0.8
accuracy is roughly ±11 pp: FP8 (78 % normalised) and Q8_0 (72 %) are not separated, and Q4_K_M
(66 %) is only on the edge. One run per configuration and unpinned GPU clocks add more noise.
Separately, a single model family cannot show whether 68–74 % is good *for its size*: that needs
peer models under the same harness, budgets and prompts.

Together these two gaps are what keep the project from being a reference. Fixing them is cheap
compared with engine work: no new architecture support is needed, only more compute time and a
fixed protocol. This is **P0** in the backlog (ORB-001, ORB-002), followed by a one-command
reproduction kit (ORB-003) so other people can actually reuse the numbers.

## Technical gaps the internal audit adds

| Gap | Measurement | Proposed fix | Task |
| --- | --- | --- | --- |
| Cold prefill collapses on long prompts | llama.cpp 2 486 tok/s @8k → 577 @30k; vLLM 3 895 → 2 395. The Ouro build has no chunked prefill | Add chunked prefill, then search chunk size the way `rustingstrata calibrate` does (256/512/1024/2048/4096, geometric mean of prefill and decode, >2 % improvement to win) | ORB-004 |
| Context quality above the training window is unproven | 44 032 tokens pass a needle probe at 37 248; no reasoning probe | Reasoning probe at 32K/44K per KV format, plus top-1/KLD comparison against the q8 baseline | ORB-005 |
| KV format chosen by capacity only | q8/q4 halves KV cost (417 → 321 KiB) but the effect on reasoning was not measured | Matrix of q8/q8, q8/q4, mixed K/V and 4-bit/TurboQuant-like formats; publish which profile is safe | ORB-005 |
| Budget is stepped, not optimised | 4 096 and 8 192 only; truncation 28 → 11 | Accuracy/cost curve over budgets; cap the thinking block where the template allows; optimise tokens-per-solved | ORB-006 |
| Speculative decoding written off too early | 1-pass self-draft: 29.7 vs 42.0 tok/s and did not fit at 16K | Re-test n-gram/suffix drafts per task; RustingStrata reports gains when output repeats the prompt and with `calibrate spec` per corpus | ORB-007 |
| Concurrency untested | No multi-client data | 1/2/4 clients at 32K; capacity plan per KV format (2 slots × 32K × 417 KiB ≈ 26 GiB) | ORB-008 |
| No common parity gate | Own grader only; engine vs quant errors not separated | Teacher-forced top-1 / KLD / PPL against a reference run, and collect tok/s, cache hits and accepted drafts from the existing `opencode-llama-swap-stats` plugin | ORB-009 |

### RustingStrata techniques that transfer

- `calibrate`: bounded deterministic search over chunk, draft count and short-prompt threshold,
  scored by `sqrt(prefill_ratio × decode_ratio)`; result cached per model/GPU/backend and only
  accepted when it beats the current default by more than 2 %. This is a direct template for ORB-004.
- Separate K and V cache formats, plus TurboQuant (Walsh rotation + 4-bit Lloyd-Max centroids,
  ~28 % of an f16 cache) — a template for ORB-005. Engine numbers report ~6 % slower 32K decode and
  ~14 % slower 32K prefill for q8, so the cost must be measured, not assumed.
- `calibrate spec` runs a separate sweep per task corpus (prose, coding, user file), because the
  best draft strategy depends on the text — a template for ORB-007.
- Prompt caching, saved/restored slots and a thinking-budget flag — templates for ORB-006 and ORB-009.
- Strict teacher-forced top-1 and perplexity/KLD comparisons against llama.cpp, with near-ties
  reported rather than hidden — a template for ORB-009.

### What does not transfer

RustingStrata's expert cache, adaptive CPU/GPU expert split and 64-client batching are MoE
techniques. OrbitLM is a dense looped model whose weights (1.1–1.9 GB) fit easily in VRAM; its cost
is the four KV sets. Do not port those mechanisms. Its supported architectures include looped
Inkling 2 and SenseNova-Loop but **not** Ouro/OrbitLM, so running OrbitLM on that engine needs a new
architecture port (ORB-010), not a flag.

## Risks and guardrails

- Keep the official MATH-500 checker beside our normaliser; report raw and regraded numbers.
- Publish confidence intervals; do not claim FP8 > Q8_0 until the intervals separate.
- Do not drop the fourth pass for speed: it is worth ~4 pp more than weight precision.
- Treat 32 768 as the safe reasoning limit; 40–44K is experimental until ORB-005 passes.
- Fix clocks and repeat runs before accepting any single-digit speed difference.
- Engine benchmark numbers from external posts are self-reported; compare on this host, side by side.

See [BACKLOG.md](../BACKLOG.md) for IDs, statuses, dependencies and acceptance criteria.
