#!/usr/bin/env bash
# Build llama.cpp with Ouro (looped LM) support from PR #29823.
# Works with a system CUDA toolkit or with CUDA wheels installed by pip (nvcc + cudart + cublas + cccl).
set -euo pipefail

ROOT=${ROOT:-$HOME/orbitlm-build}
CLONE=${CLONE:-$ROOT/llama.cpp}
CUDA_ROOT=${CUDA_ROOT:-}          # e.g. /usr/local/cuda or a pip wheel prefix
BRANCH=${BRANCH:-ouro-arch}
REPO=${REPO:-https://github.com/BrandeisPatrick/llama.cpp}

mkdir -p "$ROOT"
if [ ! -d "$CLONE/.git" ]; then
  git clone --depth 1 --branch "$BRANCH" "$REPO" "$CLONE"
fi
cd "$CLONE"

FLAGS=(-DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=ON)
if [ -n "$CUDA_ROOT" ]; then
  FLAGS+=(-DGGML_CUDA=ON
          -DCMAKE_CUDA_COMPILER="$CUDA_ROOT/bin/nvcc"
          -DCUDAToolkit_ROOT="$CUDA_ROOT"
          -DCMAKE_CUDA_FLAGS="-I$CUDA_ROOT/include -I$CUDA_ROOT/include/cccl")
  # CUDA wheels do not record their own dependencies; make the linker explicit.
  FLAGS+=(-DCMAKE_EXE_LINKER_FLAGS="-L$CUDA_ROOT/lib -lcudart -lcublas"
          -DCMAKE_SHARED_LINKER_FLAGS="-L$CUDA_ROOT/lib -lcudart -lcublas")
  echo "CUDA build with $CUDA_ROOT"
else
  echo "CPU-only build (set CUDA_ROOT to enable GPU)"
fi

cmake -B build "${FLAGS[@]}"
cmake --build build --config Release -j"$(nproc)" \
      --target llama-cli llama-server llama-quantize llama-bench

echo "binaries in $CLONE/build/bin"
