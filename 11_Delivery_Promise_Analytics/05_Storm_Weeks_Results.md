# ORGEE — Phase 11: Delivery Promise Analytics

## 05 — Storm Weeks and the Warning Sign

**SQL Script:** `sql/05_storm_weeks.sql`

**Business Question:**
Are broken promises spread evenly, or do they come in storms? Is there a warning sign visible on the day an order is placed?

---

## 1. Objective

Find **when** and **where** promises break, and test a daily signal the company could check before setting a promise.

---

## 2. The warning sign: in-transit backlog

For each day, the script counts parcels handed to a carrier in the last 60 days and not yet delivered, then divides by the average deliveries per day over the previous 28 days. The result reads as **"days of work waiting in the network"**.

It uses only information known by the end of the previous day, so it could be checked when a customer places an order. The 60-day window stops 1,183 parcels that were shipped but never marked delivered from piling up forever.

The daily values are stored in `dbo.Daily_Delivery_Pressure` for reuse by the Promise Engine (file 07).

---

## 3. SQL Techniques Used

| Technique | Purpose |
|---|---|
| Week and month buckets | Time pattern of broken promises |
| `RANK() OVER`, `COUNT(*) OVER` | Ranks weeks; selects the worst 10% |
| Calendar from `Dim_Date` + correlated subqueries | Daily in-transit backlog |
| Computed column | `backlog_days` |
| `NTILE(5)` | Late rate by backlog quintile |

---

## 4. Results

### 4.1 Broken promises by month

![Late by month](images/05A_late_by_month.png)

Most months stay near 3%. Three stand out:

| Month | Orders | Late | Avg review |
|---|---:|---:|---:|
| Nov 2017 | 7,237 | 12.26% | 3.99★ |
| Feb 2018 | 6,507 | 14.02% | 3.88★ |
| Mar 2018 | 6,948 | **18.65%** | **3.81★** |
| Jun 2018 (for contrast) | 6,072 | 1.17% | 4.31★ |

### 4.2 Storm weeks

![Storm weeks](images/05B_storm_weeks.png)

| Rank | Week starting | Orders | Late |
|:-:|---|---:|---:|
| 1 | 26 Feb 2018 | 1,833 | 26.02% |
| 2 | 5 Mar 2018 | 1,581 | 24.41% |
| 3 | 12 Mar 2018 | 1,526 | 20.64% |
| 4 | 19 Feb 2018 | 1,698 | 18.79% |
| 5 | 20 Nov 2017 (Black Friday week) | 2,891 | 17.12% |

![Storm concentration](images/05C_storm_concentration.png)

| Weeks with 300+ orders | Storm weeks (worst 10%) | Share of all broken promises | Share of all orders |
|---:|---:|---:|---:|
| 83 | 8 | **42.4%** | 15.6% |

### 4.3 Where promises break most

![Late by state](images/05D_late_by_state.png)

Northeast states are worst: **AL 20.81%**, MA 17.13%, SE 14.97%, PI 13.80%, CE 13.67%. Rio de Janeiro (12,211 orders) is at 11.92%. São Paulo, the largest market (40,266 orders), is at 4.44%.

### 4.4 The warning sign works

![Backlog quintiles](images/05E_backlog_quintiles.png)

| Backlog quintile | Backlog (days of work) | Orders | Late |
|:-:|---|---:|---:|
| 1 (lowest) | 2.35 – 8.46 | 18,636 | 4.10% |
| 2 | 8.46 – 9.23 | 18,635 | 4.09% |
| 3 | 9.23 – 10.42 | 18,635 | 4.09% |
| 4 | 10.42 – 13.59 | 18,635 | 8.73% |
| 5 (highest) | 13.59 – 20.19 | 18,635 | **12.92%** |

---

## 5. Interpretation

- Broken promises are not a steady background rate. **Eight bad weeks produce 42.4% of them.** The biggest storm (late February to mid-March 2018) pushed weekly late rates to 26%, and that month's average rating fell to 3.81★.
- The second storm came with Black Friday 2017: the busiest week of the dataset (2,891 orders) also broke 17% of its promises.
- Distance matters: most orders ship from São Paulo sellers, and Northeast customers, the farthest away, see the most broken promises.
- The in-transit backlog separates calm days from storm days: when it is high, new orders break their promise about **3 times as often** (12.92% vs 4.10%).

---

## 6. Business Implication

Because broken promises cluster in time, a fixed promise for every day of the year is the wrong tool. The company can see a storm building in its own parcel data and adjust promises before customers are let down. File 07 tests exactly that.
