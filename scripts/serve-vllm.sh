#!/usr/bin/env bash
# Serve OrbitLM with vLLM (FP8 weights, fp8 KV). Requires the orbit_vllm plugin.
# usage: serve-vllm.sh [ctx] [passes] [port]
set -euo pipefail

CTX=${1:-26624}
PASSES=${2:-4}
PORT=${3:-18080}
MODEL=${MODEL:-$HOME/models/OrbitLM-1.8B-Thinking}
PYTHON=${PYTHON:-python3}
UTIL=${UTIL:-0.94}

ARGS=(--host 127.0.0.1 --port "$PORT" --model "$MODEL" --served-model-name orbitlm
      --trust-remote-code --reasoning-parser qwen3 --quantization fp8
      --kv-cache-dtype fp8 --max-model-len "$CTX" --gpu-memory-utilization "$UTIL"
      --max-num-seqs 2)

if [ "$PASSES" != "4" ]; then
  ARGS+=(--hf-overrides "{\"total_ut_steps\": $PASSES}")
fi

exec "$PYTHON" -m vllm.entrypoints.openai.api_server "${ARGS[@]}"
