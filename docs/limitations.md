# Limitations

Read these before quoting a number.

## Statistical

- **50 problems is small.** At 80 % accuracy the 95 % interval is roughly ±11 pp. FP8 (78 %) and
  Q8_0 (72 %) are therefore *not* statistically separated. Q4_K_M (66 %) sits on the edge.
- **One run per configuration.** No repetitions, no pinned GPU clocks; decode numbers move ±5 %.
- **Our grader, not the official one.** LaTeX forms (`\dfrac` vs `\frac14`), thousands separators
  (`10,\!080` vs `10080`) and unit suffixes (`76` vs `76^\circ`) are counted as misses. Regraded
  numbers differ from raw by up to 4 pp; both are reported.

## Methodological

- **Budget drives the score.** At 4096 tokens a third of the answers never finish. The 8192 pass is
  the fair comparison; the 4096 pass is kept to show the effect.
- **Cold vs cached prefill.** Our first prefill numbers for vLLM were inflated by prefix caching and
  are superseded. Only the cache-off table is comparable.
- **Needle tests are not reasoning tests.** 40–44K contexts retrieve a planted string; nobody has
  shown that reasoning quality survives beyond the 32K training window.
- **vLLM 4096 raw data.** The per-case JSON was overwritten by the 8192 rerun (temperature 0 produced
  identical output); only its aggregate remains.

## Platform

- **WSL2 mirrored networking** intermittently fails to publish `0.0.0.0` listeners; all runs bind
  `127.0.0.1`. A dead-looking port usually means the engine died at init, not a firewall.
- **The llama.cpp build uses an unmerged PR** (#29823) and CUDA 13.5 wheels, although the host's
  standing preference was CUDA 12.x. vLLM 0.34 itself ships cu130 wheels, so the stack was already 13.
- **Windows scheduled tasks** were used to survive network drops; that is an operational detail, not
  part of the measurement.

## Scope

- Only one GPU (16 GB Ada), one driver, one WSL kernel.
- No MTP/speculative decoding result is published here: self-speculation with a 1-pass draft was
  slower (29.7 vs 42.0 tok/s) and did not fit at 16K context.
- Multi-user concurrency was not tested; concurrency at these context lengths is ~1.0–1.5×.
