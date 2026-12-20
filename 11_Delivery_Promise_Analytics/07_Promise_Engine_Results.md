# ORGEE — Phase 11: Delivery Promise Analytics

## 07 — The Promise Engine (Storm Rule)

**Python Script:** `python/07_promise_engine.py`

**Business Question:**
Can the company break fewer delivery promises without simply promising longer delivery to everyone?

---

## 1. Objective

File 05 showed that broken promises cluster in storms and that the in-transit backlog warns of them. This script tests a simple policy built on that signal.

**Storm rule:** when the in-transit backlog on the day of purchase is above a threshold, add K days to the promise. On all other days, keep Olist's promise unchanged.

---

## 2. Honest test design

| Choice | Why |
|---|---|
| Thresholds learned on **Mar–Dec 2017** orders only | The rule never sees the period it is judged on |
| Tested on **52,462 orders from 2018** | Out-of-time test, like a real rollout |
| Compared with **flat padding** (the same average extra days for every order) | Padding everything always breaks fewer promises; the real question is whether targeting beats it |
| Same population and rules as `vw_Promise_Orders` and `Daily_Delivery_Pressure` | Results agree with the SQL files |

---

## 3. Results

**Olist today (2018 test orders):** average promise **23.43 days**, **7.61%** of promises broken.

All 12 combinations tested (output: `results/07_storm_rule_results.csv`):

| Threshold (2017 percentile) | Extra days in storm | Orders in storm | Avg promise | Broken: storm rule | Broken: flat padding | Storm rule advantage |
|:-:|:-:|---:|---:|---:|---:|---:|
| 60th (10.69 days) | 3 | 36.41% | 24.53 | 6.40% | 6.60% | 0.20 pts |
| 60th | 5 | 36.41% | 25.25 | 5.75% | 6.14% | 0.38 pts |
| 60th | 7 | 36.41% | 25.98 | 5.10% | 5.69% | 0.58 pts |
| 60th | 10 | 36.41% | 27.07 | 4.47% | 5.06% | 0.60 pts |
| 70th (12.23 days) | 3 | 28.94% | 24.30 | 6.57% | 6.79% | 0.22 pts |
| 70th | 5 | 28.94% | 24.88 | 6.00% | 6.38% | 0.38 pts |
| 70th | 7 | 28.94% | 25.46 | 5.42% | 6.01% | 0.58 pts |
| 70th | 10 | 28.94% | 26.33 | 4.85% | 5.47% | 0.63 pts |
| 80th (13.49 days) | 3 | 21.88% | 24.09 | 6.74% | 6.99% | 0.24 pts |
| 80th | 5 | 21.88% | 24.53 | 6.26% | 6.60% | 0.34 pts |
| 80th | 7 | 21.88% | 24.96 | 5.78% | 6.32% | 0.54 pts |
| **80th** | **10** | **21.88%** | **25.62** | **5.29%** | **5.91%** | **0.62 pts** |

### Recommended rule

Add **10 days** when the backlog is above **13.49 days** of normal deliveries (2017's 80th percentile).

| Policy | Avg promise | Broken promises |
|---|---:|---:|
| Olist today | 23.43 days | 7.61% |
| Flat padding (+2.19 days for everyone) | 25.62 days | 5.91% |
| **Storm rule** (+10 days for 21.88% of orders) | 25.62 days | **5.29%** |

---

## 4. Interpretation

- The storm rule breaks about **30% fewer promises** than Olist today (7.61% → 5.29%), changing the promise for only about one order in five.
- At the same average promise length, it beats flat padding (5.29% vs 5.91%), and it does so in **all 12 combinations** tested. Targeting the extra days to storm days is better than spreading them evenly.
- The recommended rule uses the highest threshold tested, so it touches the fewest orders, and among those options it gives the largest advantage over flat padding.

**What did not work** (exploratory checks during the analysis, not included in the scripts):
- A per-route promise rule from past delivery times did not beat Olist's promises at the same average length.
- A signal based on how late recent deliveries were reacted only after a storm had passed, and did worse than flat padding.

---

## 5. Limitations

- **Sales impact is unknown.** A longer promise may make some shoppers buy less. Olist has no browsing data to measure this.
- **One test period** (January to August 2018).
- **Promise length vs trust is a business choice.** The website Promise Simulator shows the trade-off for every option above.

---

## 6. Business Implication

Rather than promising longer delivery all year, the company should watch its own in-transit backlog and **extend promises only when a storm is building**. The next step is an A/B test of the storm rule that measures both conversion and broken promises.
