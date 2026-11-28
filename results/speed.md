# Speed

Prompts of ~143 / 2 183 / 8 903 tokens, temperature 0, thinking disabled for short runs.
Decode measured from streaming deltas; TTFT from the first non-empty delta.

## Decode and TTFT

| Variant | Weights | KV | Context | Decode tok/s | TTFT (143 tok) | 8.9k prompt, s |
|---|---|---|---|---|---|---|
| vLLM, 4 passes | FP8 W8A8 (2.39 GiB) | fp8 | 26 624 | 42.0 | 0.089 | 2.73 |
| vLLM, 3 passes | FP8 W8A8 | fp8 | 30 720 | 53.8 | 0.264 | 2.41 |
| llama.cpp | Q8_0 (1.84 GiB) | q8/q8 | 32 768 | 40.2 | 0.085 | 4.23 |
| llama.cpp | Q4_K_M (1.10 GiB) | q8/q4 | 32 768 | **57.4** | 0.087 | 6.60 |
| vLLM reference | bf16 (3.47 GiB) | fp8 | 16 384 | 25.4 | 0.342 | 3.55 |

FP8 weights alone are worth +65 % decode against bf16 (25.4 → 42.0 tok/s): decoding is
memory-bandwidth bound and the weights shrink by 1.4 GiB.

## Cold prefill (prefix cache disabled)

| Variant | 4k | 8k | 13–16k | 21–24k | 26–30k |
|---|---|---|---|---|---|
| bf16, 16K | 2 806 | 2 987 | 2 549 | — | — |
| FP8 4 passes | 4 359 | 3 895 | 3 063 | 2 510 | 2 395 |
| FP8 3 passes | **5 765** | **5 194** | **4 105** | **3 362** | **2 995** |
| GGUF Q8_0 | — | 2 486 | 964 | 664 | 577 |
| GGUF Q4_K_M | — | 2 422 | 1 405 | 1 032 | 883 |

With a shared prefix already cached, effective prefill rises to 2.4–4.0k (llama.cpp) and
9.7–16.5k tok/s (vLLM). The widely quoted “vLLM is 3× faster at prefill” is true for cold prompts and
roughly 2–4× on long ones; it is not a property of the quant format alone.

## Notes

- GGUF dequantises weights inside GEMM, which costs compute on prefill (Q4 pays more than Q8).
- This llama.cpp build has no chunked prefill, so long prompts are one kernel pass.
- Raw ladders: `raw/ladder-*.log`; prefill timing in `raw/`.
