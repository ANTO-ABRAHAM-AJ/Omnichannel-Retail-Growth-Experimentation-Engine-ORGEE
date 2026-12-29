# ORGEE — Phase 11: Delivery Promise Analytics
## 08 — Storm Rule Launch Pack

**Business Question:**
> **Should the company launch the storm rule, and if so, how?**

**What this document is:**
Files 01 to 07 found the problem and tested a fix on past orders. This document is the next step a Business Analyst takes: the business case for a manager, and the requirements, user stories and rollout plan for the team that would build it.

**Data used:**
Only numbers already produced in files 01 to 07. Nothing new is measured here. Where a number is a planning estimate, it is labeled as one.

---

# Part A: The decision (for a manager)

## 1. Problem

At the same delivery time, an order that arrives after its promised date gets about **1.25 fewer stars** and **+36.88 points more bad reviews** (file 04, matched on route and exact delivery days). Broken promises cost about **2,353 extra bad reviews** (file 06). Customers whose first order was late came back less often (**3.10% vs 4.13%**, a signal only, not matched).

Olist already pads its promises (92.01% of orders arrive early), yet **7.61%** of 2018 promises still broke. They break in storms: **8 of 83 weeks hold 42.4%** of broken promises (file 05).

## 2. Options

All three were tested on the same **52,462 orders from 2018**, with the backlog thresholds learned on 2017 data only; the chosen setting is one of 12 threshold and extra-day combinations compared on the 2018 orders (file 07).

| Option | What changes | Avg promise | Broken promises |
|---|---|---:|---:|
| A. Do nothing | Nothing | 23.43 days | 7.61% |
| B. Flat padding | +2.19 days on every order | 25.62 days | 5.91% |
| **C. Storm rule** | **+10 days only when the in-transit backlog is above 13.49 days of normal deliveries (21.88% of orders)** | **25.62 days** | **5.29%** |

## 3. Cost, benefit and risk

| | B. Flat padding | C. Storm rule |
|---|---|---|
| **Benefit** | 1.70 points fewer broken promises | **2.32 points fewer** (about 30% fewer than today) |
| **Customer cost** | Every customer sees a later date | 4 in 5 customers see no change; 1 in 5 sees +10 days |
| **Build cost** | Very low (one constant) | Low: one daily number (the backlog) and one threshold |
| **Main risk** | Longer dates may lower conversion on every order | Longer dates may lower conversion on storm days |
| **Unknown** | Sales impact | Sales impact |

**Why C over B:** at exactly the same average promise length, C breaks fewer promises (5.29% vs 5.91%), and it won in **all 12 threshold and extra-day combinations** tested. Spending the extra days where storms happen works better than spreading them evenly.

**What we cannot say yet:** how many shoppers would not buy because of a later date. Olist has no browsing data. This is why the recommendation is a test, not a full launch.

## 4. Recommendation

**Run the storm rule as a controlled test before a full launch.** Launch fully only if broken promises fall and conversion does not drop beyond the guardrail (section 9).

Also: prioritize carrier capacity on the Northeast routes in storm periods (AL 20.81%, MA 17.13%, SE 14.97% late; file 05).

---

# Part B: How to launch it (for the team)

## 5. Stakeholders

| Stakeholder | What they want | What the storm rule means for them | Possible conflict |
|---|---|---|---|
| Customers | A date they can trust | On storm days, a later but more reliable date | Some prefer a short date, even if risky |
| Marketing / growth | High conversion | Later dates on about 1 in 5 orders | Worried about lost sales (the guardrail answers this) |
| Logistics / carriers | Fewer complaints, steady volume | Early warning when a storm is building | Must share accurate in-transit data every day |
| Sellers | Good ratings, more sales | Fewer 1-star reviews from late orders | Same conversion worry as marketing |
| Customer support | Fewer "where is my order?" contacts | Fewer late orders on storm days | None expected |
| Data / engineering | A rule that is simple to run | One daily number and one threshold | Needs monitoring if the threshold drifts |

## 6. Process: today vs with the storm rule

**Today (AS-IS)**
1. Customer places an order.
2. The system calculates the promised date (Olist's own estimate).
3. The date is shown at checkout and in the confirmation.
4. On storm days the same estimate is used, so many promises break.

**With the storm rule (TO-BE)**
1. Every morning, the backlog is calculated: orders shipped but not yet delivered (last 60 days), divided by normal daily deliveries (28-day baseline) = **days of normal deliveries**.
2. If the backlog is above **13.49 days**, the day is flagged as a **storm day**.
3. Customer places an order; the system calculates Olist's estimate as today.
4. **On a storm day, 10 days are added** before the date is shown. On other days nothing changes.
5. The date is shown at checkout and in the confirmation, as today.

## 7. Requirements

**Business requirements**

| ID | Requirement |
|---|---|
| BR-01 | Reduce broken delivery promises without making every customer wait longer. |
| BR-02 | Do not reduce conversion beyond the agreed guardrail. |
| BR-03 | Keep the rule simple enough for operations to explain and monitor. |

**Functional requirements**

| ID | Requirement |
|---|---|
| FR-01 | Calculate the in-transit backlog once a day, before the first order of the day, using the definition in section 6. |
| FR-02 | Flag the day as a storm day when the backlog is above the threshold (start value: 13.49 days). |
| FR-03 | On a storm day, add the extra days (start value: 10) to the standard promise for every new order. |
| FR-04 | The threshold and the extra days must be settings that operations can change without a code release. |
| FR-05 | Record for every order: storm flag, standard promise, final promise, test group. |
| FR-06 | Show the same final promise everywhere the customer sees a date (checkout, confirmation, tracking). |
| FR-07 | A daily report shows the backlog, the storm flag, and broken-promise rates by test group. |

**Non-functional requirements**

| ID | Requirement |
|---|---|
| NFR-01 | If the backlog cannot be calculated, use the standard promise (fail safe: never block checkout). |
| NFR-02 | The promise calculation must not slow down checkout noticeably. |
| NFR-03 | Every change to the threshold or extra days is logged with the date and the person who made it. |

**Edge cases**

| Case | Handling |
|---|---|
| Backlog data missing or late | Standard promise (NFR-01); alert the data team. |
| Order placed exactly on the threshold | Not a storm day (strictly above the threshold). |
| A storm starts during the day | The flag is set once a day; the next morning's value applies. |
| Orders from several sellers | Use the same route rule as the analysis (first item's seller). |
| Very long routes that already break often (for example AL) | Same rule in the first test; a route-level rule is a later idea (a simple per-route rule did not beat Olist in file 07). |

## 8. User stories (Jira backlog)

**Epic 1: Storm signal**

| Story | As a… | I want… | So that… | Acceptance criteria |
|---|---|---|---|---|
| US-01 | operations manager | the in-transit backlog calculated every morning | I know if a storm is building | Given yesterday's shipments and deliveries, when the daily job runs, then the backlog (days of normal deliveries) is stored for today, matching the definition in section 6. |
| US-02 | operations manager | each day flagged as storm or normal | promises can react automatically | Given a backlog above the threshold, then today's flag = storm; at or below, flag = normal. |
| US-03 | operations manager | to change the threshold and extra days myself | I can tune the rule without engineering | Given a new value saved in settings, then the next day's calculation uses it, and the change is logged (NFR-03). |

**Epic 2: Customer promise**

| Story | As a… | I want… | So that… | Acceptance criteria |
|---|---|---|---|---|
| US-04 | customer | a delivery date I can trust, even on busy days | I can plan around it | Given a storm day and an order in the test group, then the shown date = standard promise + extra days; given a normal day, then the shown date = standard promise. |
| US-05 | customer | the same date at checkout, in the confirmation and in tracking | I'm not confused | Given any order, then all three places show the same final promise. |
| US-06 | customer | checkout to work even if the storm data fails | I can still buy | Given the backlog is missing, then the standard promise is shown and checkout completes. |

**Epic 3: Test and decision**

| Story | As a… | I want… | So that… | Acceptance criteria |
|---|---|---|---|---|
| US-07 | analyst | every order randomly assigned to control or storm rule | the comparison is fair | Given a new order, then it gets one group at random (50/50); the group split is checked daily (sample ratio check). |
| US-08 | analyst | storm flag, promises and group stored per order | I can measure the result | Given any order, then FR-05 fields are present and not empty. |
| US-09 | product manager | a daily dashboard of broken promises and conversion by group | I can decide to stop, continue or launch | Given the test is running, then the dashboard shows both groups, storm days only and all days, refreshed daily. |

## 9. Rollout test plan

| Item | Plan |
|---|---|
| Design | A/B test: each new order randomly gets **control** (standard promise) or **storm rule**. Randomizing by order, not by day, keeps storm days in both groups. |
| Primary metric | **Broken-promise rate** (delivered after the promised date). |
| Secondary metrics | Average review stars; share of bad reviews (1–2★); repeat purchase. |
| Guardrail | **Conversion rate** (orders ÷ checkout visits). Stop if the storm rule group is clearly lower on storm days. The exact limit is agreed with marketing before the test starts. |
| Size (planning estimate) | To detect 7.61% → 5.29% with 95% confidence and 80% power: about **1,800 orders per group**. The guardrail needs many more, because a small drop in conversion is harder to detect; this sets the real test length. |
| Length | Long enough to include storm days. Storms are not every week (8 of 83 weeks), so the test must run until enough storm-day orders are collected, not for a fixed number of days. |
| Checks before reading results | Sample ratio check (50/50 split); storm flag present on every order; no change to the control group's promises. |
| Decision rule | **Launch:** broken promises down, guardrail holds. **Iterate:** broken promises down, conversion falls on storm days (try fewer extra days, such as +7, which still beat flat padding in file 07). **Stop:** broken promises not down. |

## 10. KPI tree

```
Customer trust in delivery (business KPI)
├── Broken-promise rate (product KPI) ← the storm rule moves this
│   ├── Storm-day broken-promise rate (driver)
│   └── Normal-day broken-promise rate (driver; should not change)
├── Average review stars (outcome)
├── Bad-review share, 1–2★ (outcome)
└── Repeat purchase rate (long-term outcome)

Guardrail: conversion rate (must not fall beyond the agreed limit)
```

## 11. Risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Later dates lower conversion | Medium | High | Guardrail metric; start with a test; option to use fewer extra days |
| The 2018 threshold no longer fits (the network changes) | Medium | Medium | Threshold is a setting (FR-04); review it every quarter against the latest year |
| Late or missing in-transit data | Low | Medium | Fail safe to the standard promise (NFR-01); alert |
| Effect smaller in real life than in the backtest | Medium | Medium | That is why the test comes first; the backtest is one period (Jan–Aug 2018) |
| The matched effect (−1.25★) is overestimated, because late orders may differ in ways not recorded | Low–Medium | Medium | The test measures stars directly, so the decision does not depend on the observational estimate |

---

## 12. Summary

The storm rule is a small change: one daily number, one threshold, one setting. In the 2018 backtest it broke about 30% fewer promises than Olist today, and fewer than padding every order by the same amount. Its only unknown is the sales cost of later dates. The right next step is a controlled test with conversion as the guardrail, and the requirements and stories above are what the team would need to run it.
