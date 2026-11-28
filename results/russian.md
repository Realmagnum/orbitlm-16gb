# Russian language quality

Eight tasks, temperature 0.3, identical prompts for every variant. The automatic checks are crude on
purpose (keyword presence, forbidden patterns); the samples matter more than the score.

| Task | What it checks |
|---|---|
| `explain` | TCP vs UDP in ≤120 words, Russian |
| `math_ru` | 240 kg apples, 3/8 then 40 % of remainder → must answer 90 and show steps |
| `letter` | business email asking to move a meeting to Friday 15:00 |
| `proofread` | fix punctuation in a sentence with a missing comma before «потому что» |
| `style` | rewrite a casual sentence in official business register |
| `term` | explain «кэш-промах» (cache miss) with a real-life example |
| `summary` | compress a paragraph to two sentences, keep all numbers |
| `creative` | 150–200 word story about a programmer finding their own old comment |

## Scores

| Variant | Score | Failure |
|---|---|---|
| vLLM FP8, 4 passes | 7/8 | `proofread`: returned the input unchanged |
| llama.cpp Q8_0 | 7/8 | `proofread`: returned the input unchanged |
| llama.cpp Q4_K_M | 8/8 | — |

Text metrics: Latin share 0–0.16 (LaTeX and terms), maximum repeated 6-gram count ≤2, unique-word
ratio 0.35–0.95. No degeneration, no English leakage, answers terminate cleanly.

## What it does well

- Grammar, agreement, cases: clean across all variants.
- Business register is convincing (`Уважаемый [Имя коллеги]…`), and the style rewrite drops the
  colloquial «подвинуть».
- Summarisation keeps every number (14 offices, 9 in Russia, 5 abroad, 37 %, 12,4 bn, 6 %).
- Russian reasoning in the word problem: all three variants reach 90 kg with correct steps.

## What it does badly

1. **Editing.** Two of three variants copied the sentence back with the punctuation error intact —
   an instruction-following failure, not a knowledge gap.
2. **Analogies.** The formal definition of a cache miss is correct, the example is not: Q8_0 offered
   “bread is not in the cache, so you go to the kitchen”, which is nonsense as a cache model. Q4_K_M
   gave the only sound analogy (“looking for a book in your room”).
3. **Diversity.** All three produced nearly the same story, with the same beats («он улыбнулся»,
   «это его душа», «это его память»). Coherent, but templated.

Raw samples: `raw/ru-quality-*.json`.
