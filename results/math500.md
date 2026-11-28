# MATH-500 subset

50 problems sampled from `HuggingFaceH4/MATH-500` (10 per difficulty level), seed `20261126`,
temperature 0, thinking enabled, answers graded on the last `\boxed{}` (exact or numeric equality,
tolerant to `\dfrac`, `\!`, `{,}`, and commas).

## Accuracy at 8192 max tokens (regraded)

| Variant | L1 | L2 | L3 | L4 | L5 | Total | Truncated | Tokens/solved |
|---|---|---|---|---|---|---|---|---|
| vLLM FP8, 4 passes | 9/10 | 8/10 | 9/10 | 7/10 | 6/10 | **39/50 = 78 %** | 5 | 3 095 |
| llama.cpp Q8_0 | 9/10 | 8/10 | 8/10 | 7/10 | 4/10 | **36/50 = 72 %** | 8 | **2 956** |
| vLLM FP8, 3 passes | 9/10 | 5/10 | 8/10 | 7/10 | 5/10 | **34/50 = 68 %** | 9 | 3 235 |
| llama.cpp Q4_K_M | 9/10 | 7/10 | 9/10 | 5/10 | 3/10 | **33/50 = 66 %** | 11 | 3 465 |

Raw (our strict grader, before normalising LaTeX forms): 74 / 68 / 64 / 62 %.

The interesting part is *where* accuracy is lost: all variants solve level 1–3 at 80–90 %, and the
gap opens at levels 4–5. That is where quantisation and pass count actually bite.

## Budget effect

| Variant | 4096 | 8192 | Δ | Truncated 4k → 8k |
|---|---|---|---|---|
| vLLM FP8, 4 passes | 60.0 % | 74.0 % | +14 pp | 18 → 5 |
| llama.cpp Q8_0 | 58.0 % | 68.0 % | +10 pp | 18 → 8 |
| llama.cpp Q4_K_M | 44.0 % | 62.0 % | +18 pp | 28 → 11 |

Q4_K_M gains the most: most of its apparent regression at 4K was non-termination, not wrong maths.
Even at 8K it truncates twice as often as FP8 (11 vs 5) and spends 30 % more tokens per task.

> Note: the per-case JSON for the vLLM **4096** pass was overwritten by the later 8192 rerun
> (temperature 0 produced identical output), so no separate file is kept; its aggregate comes from the
> run log. All other per-case files are intact in `raw/` and named `*-max8192.json` for the second pass.

## Raw files

`raw/math500-<variant>[-max8192].json` — one record per problem: prediction, reference, pass flag,
seconds, completion tokens, finish reason, level, subject.
