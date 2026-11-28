#!/usr/bin/env bash
# Convert OrbitLM to GGUF f16 and quantize it to Q8_0 and Q4_K_M.
set -euo pipefail

MODEL_DIR=${MODEL_DIR:-$HOME/models/OrbitLM-1.8B-Thinking}
OUT_DIR=${OUT_DIR:-$HOME/models/OrbitLM-1.8B-Thinking/gguf}
LLAMA=${LLAMA:-$HOME/orbitlm-build/llama.cpp}
PYTHON=${PYTHON:-python3}
QUANTS=${QUANTS:-"Q8_0 Q4_K_M"}

mkdir -p "$OUT_DIR"
cd "$LLAMA"

echo "== convert f16 =="
PYTHONPATH="$LLAMA/gguf-py" "$PYTHON" convert_hf_to_gguf.py "$MODEL_DIR" \
  --outtype f16 --outfile "$OUT_DIR/orbitlm-f16.gguf"

for q in $QUANTS; do
  echo "== quantize $q =="
  build/bin/llama-quantize "$OUT_DIR/orbitlm-f16.gguf" "$OUT_DIR/orbitlm-$q.gguf" "$q"
done

echo "== artifacts =="
ls -l "$OUT_DIR"/orbitlm-*.gguf
sha256sum "$OUT_DIR"/orbitlm-*.gguf
