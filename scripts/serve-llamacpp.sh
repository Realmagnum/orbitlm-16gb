#!/usr/bin/env bash
# Serve a GGUF quant of OrbitLM with a quantized KV cache.
# usage: serve-llamacpp.sh [Q8_0|Q4_K_M] [ctx] [kv-k] [kv-v] [port]
set -euo pipefail

QUANT=${1:-Q8_0}
CTX=${2:-32768}
KVK=${3:-q8_0}
KVV=${4:-q4_0}
PORT=${5:-18080}
MODEL=${MODEL:-$HOME/models/OrbitLM-1.8B-Thinking/gguf/orbitlm-$QUANT.gguf}
LLAMA=${LLAMA:-$HOME/orbitlm-build/llama.cpp}
ROPE=${ROPE:-}                    # e.g. "--rope-scaling yarn --rope-scale 1.344" for >32K

[ -f "$MODEL" ] || { echo "missing model: $MODEL (run scripts/convert-quantize.sh)"; exit 1; }

exec "$LLAMA/build/bin/llama-server" \
  -m "$MODEL" -c "$CTX" -ctk "$KVK" -ctv "$KVV" \
  -ngl 99 -np 1 -fa on $ROPE \
  --host 127.0.0.1 --port "$PORT" --alias orbitlm
