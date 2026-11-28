# Reproduction

Everything below was run on: RTX 4060 Ti 16 GB, driver 610.88, Ubuntu 24.04 under WSL2, 64 GB RAM.

## 0. Base model

```bash
hf download ai-forever/OrbitLM-1.8B-Thinking --local-dir ~/models/OrbitLM-1.8B-Thinking
# model.safetensors: 7 422 654 740 bytes
# sha256: b3b254173c611cae237a89181f9d4b04e32e58a2137af73d7ae0efd2729a5d3c
```

## 1. llama.cpp with Ouro

```bash
export CUDA_ROOT=/path/to/cuda            # system toolkit, or a prefix assembled from pip wheels
./scripts/build-llama-ouro.sh             # clone BrandeisPatrick/llama.cpp@ouro-arch and build
```

If you have no system CUDA toolkit, the wheels work:

```bash
pip install nvidia-cuda-nvcc nvidia-cuda-crt nvidia-cuda-runtime nvidia-cublas nvidia-cuda-cccl
# then assemble bin/include/lib into one prefix and pass it as CUDA_ROOT
```

Three build traps we hit:

- CUDA 13 headers need `nv/target` from **cccl** and `cub/cub.cuh` from `include/cccl`.
- Wheel libraries have no unversioned symlinks; link explicitly with `-lcudart -lcublas`.
- The existing upstream tree may be older than the PR; clone the fork branch instead of applying the
  `.diff` to an old checkout.

## 2. Convert and quantize

```bash
./scripts/convert-quantize.sh
# produces orbitlm-Q8_0.gguf and orbitlm-Q4_K_M.gguf, prints sha256
```

## 3. Serve

```bash
# 32K native, quantized KV
./scripts/serve-llamacpp.sh Q8_0 32768 q8_0 q8_0 18080

# 40K with yarn (experimental)
ROPE="--rope-scaling yarn --rope-scale 1.25" ./scripts/serve-llamacpp.sh Q4_K_M 40960 q8_0 q4_0 18080

# vLLM path (FP8 weights, needs the orbit_vllm plugin: pip install ./vllm_plugin)
./scripts/serve-vllm.sh 26624 4 18080
```

## 4. Measure

```bash
python3 scripts/bench.py  http://127.0.0.1:18080 orbitlm
python3 scripts/ladder.py http://127.0.0.1:18080 orbitlm 4000,8000,16000,24000,30000
python3 scripts/kv-slope.sh /path/orbitlm-Q8_0.gguf q8_q8kv q8_0 q8_0     # KV per token
python3 scripts/yarn-probe.sh /path/orbitlm-Q4_K_M.gguf q4_40k 40960 1.25 q8_0 q4_0
python3 scripts/math500.py  http://127.0.0.1:18080 orbitlm --limit 50 --stratify --maxtok 8192
python3 scripts/ru_quality.py http://127.0.0.1:18080 orbitlm
bash    scripts/cpu-bench.sh
```

## 5. Check against published numbers

`results/summary.json` holds the aggregates produced from `results/raw/*.json`. The per-case files let
you recompute accuracy and token cost yourself:

```bash
python3 - <<'PY'
import json
rows = json.load(open("results/raw/math500-vllm4-max8192.json"))
print(sum(r["hit"] for r in rows), "/", len(rows))
print(sum(r["completion_tokens"] for r in rows))
PY
```
