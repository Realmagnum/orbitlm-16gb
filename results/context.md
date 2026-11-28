# Context ceiling

Measured on RTX 4060 Ti 16 GB. Two load points (`-c 8192` and `-c 32768`) per weights/KV combination
give VRAM slope, i.e. KV bytes per token; the maximum is then computed against a ~15.1 GiB budget and
confirmed by actually loading the context and running a needle probe.

## KV cost

| Weights | KV | KV/token | VRAM @32K | Computed max context |
|---|---|---|---|---|
| Q8_0 (1.84 GiB) | q8_0 / q8_0 | 417 KiB | 15 457 MiB | 32 530 |
| Q8_0 | q8_0 / q4_0 | 321 KiB | 12 387 MiB | 42 250 |
| Q4_K_M (1.10 GiB) | q8_0 / q8_0 | 417 KiB | 14 855 MiB | 34 030 |
| Q4_K_M | q8_0 / q4_0 | 321 KiB | 11 785 MiB | 44 170 |

For comparison, a 1.8 B dense model normally needs ~96 KiB per token. The ×4 comes from caching K/V
for each of the four passes, and ×2 more from 16 KV heads instead of GQA.

## Verified beyond the training window

`--rope-scaling yarn --rope-scale <ctx/32768>`, needle placed at 50 % depth, five-character code.

| Config | Context | VRAM | Needle |
|---|---|---|---|
| Q4_K_M + q8/q4, yarn ×1.25 | 40 960 | 14 353 MiB | PASS @ 34 530 |
| Q8_0 + q8/q4, yarn ×1.25 | 40 960 | 14 955 MiB | PASS @ 34 530 |
| Q4_K_M + q8/q4, yarn ×1.344 | **44 032** | 15 315 MiB | PASS @ 37 248 |
| Q8_0 + q8/q4, yarn ×1.281 | **41 984** | 15 275 MiB | PASS @ 35 436 |

llama.cpp warns `n_ctx_seq > n_ctx_train (32768) -- possible training context overflow`. Needle
retrieval proves the context is stored and addressable; it does **not** prove that reasoning quality
holds beyond 32K. Treat 32 768 as the safe limit and 40–44K as experimental.

## Why vLLM cannot follow

`--kv-cache-dtype` accepts only `fp16/bfloat16/fp8*`; there is no INT4 KV. CPU offloading
(`--kv-offloading-size`) creates the buffer but does not extend a single sequence: at 32 000 tokens
the engine reports 10.1 GiB of usable KV and fails with “estimated maximum model length 27 584”.
