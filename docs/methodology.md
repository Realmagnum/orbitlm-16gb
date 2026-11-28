# Methodology

The goal was a decision, not a leaderboard: which configuration should serve this model on one
16 GB card, and at what cost in accuracy and tokens.

## Principles

1. **One variable at a time.** Weights (bf16 / FP8 / Q8_0 / Q4_K_M), pass count (4 vs 3), KV type
   (q8 vs q4) and engine (vLLM vs llama.cpp) were changed one at a time; context, prompts, sampling
   and output budget were held fixed within a comparison.
2. **Capacity must be demonstrated.** `-c 32768` is a reservation, not proof. Every context claim is
   backed by an actual long prompt and a needle probe at depth.
3. **Cold vs cached.** Prefix/prompt caching changes prefill by 3–10×. Numbers are labelled cold
   (cache off, unique prompt) or effective (shared prefix already cached).
4. **Cost is part of quality.** For every MATH-500 case we record completion tokens, so accuracy is
   reported next to tokens per task and per *solved* task.
5. **One heavy GPU experiment at a time.** The GPU was fully freed (`models/unload`, no leftover
   engines) before each run; VRAM was recorded before and after.

## Measurement details

- Decode: streaming deltas, tokens counted from usage; short prompt 143 tokens.
- Prefill: ladder from 4K to 30K, TTFT from first delta, `prompt_tokens` from usage (tokenizer-agreed).
- Context: two load points at `-c 8192` and `-c 32768` → `MiB per token`; ceiling computed against a
  15.1 GiB budget, then verified by loading and probing.
- MATH-500: stratified 50 (10 per level), seed 20261126, temperature 0, thinking on, max_tokens 4096
  and 8192, grading on the last `\boxed{}` with a tolerant normaliser.
- Russian: 8 fixed tasks, temperature 0.3, keyword/forbidden-pattern checks plus text metrics.

## What this methodology cannot show

- A 50-problem sample has ±11 pp uncertainty at 80 % accuracy. FP8 vs Q8_0 is inside that band.
- One run per configuration; GPU clocks were not pinned.
- The grader is ours, not the official MATH-500 checker.
- Needle retrieval is not a reasoning-quality test at long context.
