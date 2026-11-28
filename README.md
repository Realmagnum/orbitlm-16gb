# OrbitLM-1.8B on a 16 GB GPU

**Goal:** find out what it actually costs to run a *looped* (recurrent-depth) language model on one
consumer GPU — and which engine, weight format and KV-cache type give the best accuracy per token
and the longest usable context.

OrbitLM-1.8B-Thinking applies one stack of 24 transformer layers **four times** to every token.
It is small on disk (1.86 B parameters, 7.4 GB bf16) but it caches a separate K/V set for every
pass, so on a 16 GB card the KV cache, not the weights, decides everything: how much context you
get, which engine you can use, and how fast it runs.

This repository contains the measurements, the scripts, the exact quantized models we built
(Q8_0 and Q4_K_M GGUF), and the reasoning behind each number.

> 🇷🇺 Русская версия: [README.ru.md](README.ru.md)

---

## TL;DR

| Question | Answer |
|---|---|
| Best accuracy on 16 GB | **74.0 %** raw / 78 % normalised, MATH-500 (vLLM, FP8, 4 passes, 26 624 ctx) |
| Best context | **44 032 tokens** (Q4_K_M + Q4 KV + yarn), needle verified at 37 248 |
| Cheapest per solved problem | **2 956 tokens** (Q8_0 GGUF, 68.0 %) — within noise of FP8 |
| Fastest decode | **57.4 tok/s** (Q4_K_M GGUF) |
| KV cost per token | **417 KiB** (Q8 KV) / **321 KiB** (Q4 KV) — for a 1.9 GB model |
| CPU-only | 7.0–9.5 tok/s decode, 37–62 tok/s prefill, 11.5–14.7 GiB RAM at 32K |
| What matters most | the **fourth pass**, not weight precision: 3 passes = 64 %, Q8 with 4 passes = 68 % |

---

## Why a looped model is different

A normal 1.8 B model keeps ~96 KiB of KV per token. OrbitLM keeps **four** sets of K/V (one per
pass) across 24 layers with 16 KV heads:

```
KV per token = 24 layers × 2 (K,V) × 16 heads × 128 dim × 4 passes
             = 393 216 elements → 384 KiB at fp8, 417 KiB with block overhead at q8
```

That is why a 1.9 GB model needs 12–15 GiB of VRAM at 32K, and why the engines diverge so sharply:

- **vLLM** has no INT4 KV cache (`fp16/bf16/fp8` only), so it stops at **27 584** tokens.
- **llama.cpp** can quantize KV to `q8_0`/`q4_0`, so it reaches **32 768** natively and **41 984–44 032**
  with `--rope-scaling yarn`, verified with a needle test.

---

## Results

### Speed (decode) and prompt processing

| Variant | Weights | KV | Context | Decode tok/s | Cold prefill tok/s (8k → 30k) |
|---|---|---|---|---|---|
| vLLM, 4 passes | FP8 W8A8 (2.39 GiB) | fp8 | 26 624 | 42.0 | 3 895 → 2 395 |
| vLLM, 3 passes | FP8 W8A8 | fp8 | 30 720 | 53.8 | 5 194 → 2 995 |
| llama.cpp | Q8_0 (1.84 GiB) | q8/q8 | 32 768 | 40.2 | 2 486 → 577 |
| llama.cpp | Q4_K_M (1.10 GiB) | q8/q4 | 32 768 | 57.4 | 2 422 → 883 |
| vLLM (reference) | bf16 (3.47 GiB) | fp8 | 16 384 | 25.4 | 2 987 → — |

Cold prefill = prefix cache disabled, unique prompt per request. With a shared prefix already in
cache, llama.cpp rises to 2.4–4.0k and vLLM to 9.7–16.5k tok/s.

### Context ceiling (measured, not estimated)

Two load points (`-c 8192`, `-c 32768`) give KV bytes per token; the ceiling is then confirmed by
actually loading the context and running a needle probe.

| Weights | KV | KV/token | VRAM @32K | Computed max | Verified (yarn) |
|---|---|---|---|---|---|
| Q8_0 | q8/q8 | 417 KiB | 15 457 MiB | 32 530 | 32 768 (native) |
| Q8_0 | q8/**q4** | 321 KiB | 12 387 MiB | 42 250 | **41 984**, needle 35 436 |
| Q4_K_M | q8/q8 | 417 KiB | 14 855 MiB | 34 030 | — |
| Q4_K_M | q8/**q4** | 321 KiB | 11 785 MiB | **44 170** | **44 032**, needle 37 248 |

### Quality: MATH-500, 50 stratified problems

10 problems per difficulty level (1–5), seed `20261126`, temperature 0, thinking enabled, answers
graded on the final `\boxed{}` (exact match or numeric equality).

![MATH-500 accuracy](results/assets/math500-accuracy.svg)

| Variant | 4096 budget | **8192 budget** | Truncated @8k | Tokens/solved @8k |
|---|---|---|---|---|
| vLLM FP8, 4 passes | 60.0 % | **74.0 %** | 5/50 | 3 095 |
| llama.cpp Q8_0 | 58.0 % | **68.0 %** | 8/50 | **2 956** |
| vLLM FP8, 3 passes | — | **64.0 %** | 9/50 | 3 235 |
| llama.cpp Q4_K_M | 44.0 % | **62.0 %** | 11/50 | 3 465 |

![Tokens per solved problem](results/assets/tokens-per-solved.svg)

Two findings worth the whole exercise:

1. **Budget, not precision, explained most of the Q4 gap.** At 4096 tokens Q4_K_M scored 44 % and was
   truncated 28 times; at 8192 it scored 62 % with 11 truncations. “Bad quant” was the wrong reading.
2. **The fourth pass beats weight precision.** A full-precision FP8 model with only 3 passes (64.0 %)
   loses to a Q8_0 model with all 4 passes (68.0 %). Dropping a pass saves 25 % compute and KV but
   costs ~10 points.

### Russian language

8 tasks (explanation, word problem, business letter, proofreading, register rewrite, term
explanation, summarisation with numbers, short story), temperature 0.3.

| Variant | Score | Failure |
|---|---|---|
| vLLM FP8 / GGUF Q8_0 | 7/8 | proofreading: returned the input unchanged |
| GGUF Q4_K_M | 8/8 | — |

Strong: grammar and agreement, business register, faithful number retention, Russian reasoning.
Weak: text editing (2 of 3 copy the input), invented analogies in explanations, low diversity in
creative writing.

### CPU-only (12 threads, no CUDA)

| Metric | Q8_0 | Q4_K_M |
|---|---|---|
| Prefill 512 / 2048 / 4096 tok/s | 46 / 41 / 37 | 62 / 57 / 49 |
| Decode tok/s (empty / 4K depth) | 7.05 / 3.39 | 9.53 / 3.95 |
| RAM at 32K context | 14.68 GiB | 11.47 GiB |

---

## The quantized models

No public GGUF existed for this architecture when we started: llama.cpp support lives in an
unmerged PR. We built the GGUF ourselves and quantized it twice.

| File | Size | bpw | SHA-256 |
|---|---|---|---|
| `orbitlm-f16.gguf` (intermediate) | 3.5 GiB | 16 | — |
| `orbitlm-Q8_0.gguf` | 1 978 166 304 B | 8.50 | `dac0b3641bb17132f854b1b5ec09f988b2dc156bac24759cdf876cf12acd0365` |
| `orbitlm-Q4_K_M.gguf` | 1 191 216 160 B | 5.11 | `c433ad1581bba7b0a9f47e0b2fef97ef3ff6ce21a5d6f3f6bd3f14145fd86668` |

**Download:** [release v1.0.0](https://github.com/Realmagnum/orbitlm-16gb/releases/tag/v1.0.0)
(`orbitlm-Q8_0.gguf`, `orbitlm-Q4_K_M.gguf`). They are also fully reproducible from the base model
with two commands — see [models/MODELS.md](models/MODELS.md). Weights are not committed to Git;
verify the SHA-256 after downloading.

---

## Quick start

**Prebuilt engine (easiest):** download
[`llama-ouro-cuda13-linux-x86_64.tar.zst`](https://github.com/Realmagnum/orbitlm-16gb/releases/download/v1.0.0/llama-ouro-cuda13-linux-x86_64.tar.zst)
(485 MB, Linux x86_64, sm_89 kernels, CUDA runtime bundled — only an NVIDIA driver ≥ 580 is needed):

```bash
tar -I zstd -xf llama-ouro-cuda13-linux-x86_64.tar.zst
./llama-ouro-dist/llama-server.sh -m orbitlm-Q8_0.gguf -c 32768 -ctk q8_0 -ctv q4_0 -ngl 99 -fa on --port 18080
```

Verified with the bundled libraries only: backend `CUDA`, pp128 2 921 tok/s, tg16 63.3 tok/s (Q4_K_M).

From source:

```bash
# 1. Build llama.cpp with Ouro support (PR #29823, CUDA 13.5 from pip wheels works)
./scripts/build-llama-ouro.sh

# 2. Convert and quantize
./scripts/convert-quantize.sh

# 3. Serve at 32K with quantized KV
./scripts/serve-llamacpp.sh Q8_0 32768 q8_0 q8_0 18080

# 4. Benchmark it
python3 scripts/bench.py http://127.0.0.1:18080 orbitlm
python3 scripts/ladder.py http://127.0.0.1:18080 orbitlm 4000,8000,16000,24000,30000
python3 scripts/math500.py http://127.0.0.1:18080 orbitlm --limit 50 --stratify --maxtok 8192
python3 scripts/ru_quality.py http://127.0.0.1:18080 orbitlm
```

For the vLLM path (FP8 weights, 26 624 ctx) see [scripts/serve-vllm.sh](scripts/serve-vllm.sh).

---

## What we would use, and when

- **Daily assistant on 16 GB:** a 125B MoE profile (Qwen3.8-Flash-Next, 256K context, 30–40 tok/s,
  experts streamed from RAM) beats this model on knowledge, context and speed. OrbitLM is not a
  replacement for it.
- **Small-footprint reasoning:** OrbitLM is genuinely good here — 1.2–1.9 GB of weights, strong
  GSM8K/MATH for its size, Russian, tool calling, and it runs on CPU.
- **If you need 32K on one 16 GB card:** llama.cpp + Q8_0 + q4_0 KV is the only configuration that
  fits, and it keeps accuracy within noise of FP8.

---

## Repository layout

```
README.md                  this file (English)
README.ru.md               Russian translation
results/                   measured tables, raw per-case JSON, charts
models/MODELS.md           quantized artifacts, checksums, reproduction
scripts/                   build, convert, serve, bench, math500, russian, cpu
docs/                      methodology, reproduction, limitations
BACKLOG.md                 prioritized improvement tasks
docs/IMPROVEMENTS.md       merged review of the measurements and what to do next
```

## Limitations

The highest-priority fixes (a larger MATH-500 sample and a peer-model comparison) are tracked in
[BACKLOG.md](BACKLOG.md); the reasoning behind them is in [docs/IMPROVEMENTS.md](docs/IMPROVEMENTS.md).

- 50 problems give ±11 pp at 0.8 accuracy: FP8 and Q8_0 are **not** statistically separated here.
- One run per variant per budget; GPU clocks were not pinned between variants.
- The grader is our own normaliser, not the official MATH-500 checker (`\dfrac` vs `\frac14`,
  `10,\!080` vs `10080`, `76` vs `76^\circ` are counted as misses).
- Contexts above 32 768 use yarn and are verified only by needle retrieval, not by reasoning quality.
- The llama.cpp build uses an unmerged PR and CUDA 13.5 (the host constraint preferred 12.x).

## Credits and licence

Model: [ai-forever/OrbitLM-1.8B-Thinking](https://huggingface.co/ai-forever/OrbitLM-1.8B-Thinking)
(Apache-2.0), architecture from the paper *Closing the Loop: Practical Training Recipes for Looped
Language Models* ([arXiv:2610.00673](https://arxiv.org/abs/2610.00673)). llama.cpp Ouro support:
[PR #29823](https://github.com/ggml-org/llama.cpp/pull/29823).

Our scripts and documentation: MIT. See [LICENSE](LICENSE).
