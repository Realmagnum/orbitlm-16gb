# Quantized models

No public GGUF existed for the Ouro architecture when this work started — llama.cpp support lives in
an unmerged pull request ([#29823](https://github.com/ggml-org/llama.cpp/pull/29823)). We converted the
Hugging Face checkpoint ourselves and produced two quants.

## Artifacts

| File | Bytes | bpw | SHA-256 |
|---|---|---|---|
| `orbitlm-f16.gguf` (intermediate, not shipped) | 3.5 GiB | 16.0 | — |
| `orbitlm-Q8_0.gguf` | 1 978 166 304 | 8.50 | `dac0b3641bb17132f854b1b5ec09f988b2dc156bac24759cdf876cf12acd0365` |
| `orbitlm-Q4_K_M.gguf` | 1 191 216 160 | 5.11 | `c433ad1581bba7b0a9f47e0b2fef97ef3ff6ce21a5d6f3f6bd3f14145fd86668` |

**Download:** [release v1.0.0](https://github.com/Realmagnum/orbitlm-16gb/releases/tag/v1.0.0).
The weight files are not committed to Git (3.2 GB total). Anyone can rebuild byte-identical files with
the steps below and verify the hashes.

## Rebuild

```bash
# llama.cpp with Ouro support
git clone --depth 1 --branch ouro-arch https://github.com/BrandeisPatrick/llama.cpp
cd llama.cpp && cmake -B build -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA=ON && cmake --build build -j

# convert (the converter lives in the tree, no pip install needed)
cd ..
PYTHONPATH=llama.cpp/gguf-py python llama.cpp/convert_hf_to_gguf.py \
    /path/to/OrbitLM-1.8B-Thinking --outtype f16 --outfile orbitlm-f16.gguf

# quantize
llama.cpp/build/bin/llama-quantize orbitlm-f16.gguf orbitlm-Q8_0.gguf   Q8_0
llama.cpp/build/bin/llama-quantize orbitlm-f16.gguf orbitlm-Q4_K_M.gguf Q4_K_M
sha256sum orbitlm-Q8_0.gguf orbitlm-Q4_K_M.gguf
```

`scripts/convert-quantize.sh` wraps exactly these steps.

## Notes

- Conversion reads the 7.4 GB `model.safetensors` and writes 267 tensors.
- `llama-bench` reports the model as `ouro 1.4B`; that is the architecture name inside llama.cpp, the
  parameter count is 1.86 B.
- Q4_K_M is 40 % smaller than Q8_0 and decodes ~40 % faster on GPU, but at a 4096-token budget it
  fails to finish reasoning far more often (28/50 vs 18/50). Use at least 8192 max tokens with it.
- Both quants load with `-ctk q8_0 -ctv q4_0` at 32 768 tokens on a 16 GB card (11.8–12.4 GiB VRAM).

## Prebuilt engine

| Asset | Size | SHA-256 |
|---|---|---|
| `llama-ouro-cuda13-linux-x86_64.tar.zst` | 484 MiB | `495bfbdbc24c58dbbcc21b3dde22662f17f9485880496cb3fcf3340cea40bb07` |

Linux x86_64 build of `BrandeisPatrick/llama.cpp@ouro-arch` (PR #29823) with CUDA 13.5, sm_89 kernels.
The CUDA runtime libraries (`libcudart`, `libcublas`, `libcublasLt`, `libnvrtc`) are bundled, so the
only host requirement is an NVIDIA driver that supports CUDA 13 (≥ 580). Contents: `bin/` with
`llama-server`, `llama-cli`, `llama-quantize`, `llama-bench` and the ggml/llama shared objects,
`lib/` with the CUDA runtime, `llama-server.sh` launcher, `README.txt`.

Verified with the bundled libraries only: backend `CUDA`, `pp128 = 2 921 tok/s`, `tg16 = 63.3 tok/s`
on the Q4_K_M quant.
