# CPU-only profile

llama.cpp built without CUDA (`cmake -DGGML_NATIVE=ON`), 12 threads, measured with `llama-bench`
(two repetitions) and by reading `llama-server` RSS at 32K context.

| Metric | Q8_0 (1.84 GiB) | Q4_K_M (1.10 GiB) |
|---|---|---|
| Prefill 512 tok/s | 46.1 | 61.6 |
| Prefill 2048 tok/s | 40.7 | 57.3 |
| Prefill 4096 tok/s | 36.6 | 49.1 |
| Decode, empty KV | 7.05 | 9.53 |
| Decode at 4K depth | 3.39 | 3.95 |
| RSS at 32K context | 14.68 GiB | 11.47 GiB |

## What it feels like

- A 2 000-token prompt costs ~50 s (Q8) or ~35 s (Q4) before the first token.
- A 200-token answer takes ~28 s (Q8) or ~21 s (Q4) with an empty cache; after 4K of context it is
  ~59 s / ~51 s.
- RAM: weights + KV (417 or 321 KiB/token) + ~1 GiB of buffers. For 8K context that is ≈5.5 GiB
  (Q8_0) and ≈4.0 GiB (Q4_K_M); 4 GiB machines are limited to short contexts.

Usable as an offline “thinker” for short math/Russian tasks; not a conversational assistant.
