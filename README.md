# Cookie Cats A/B Test: Impact of Gate Placement on Player Retention

**Decision:** Do Not Ship — Keep the first progression gate at **Level 30** (`gate_30`)  
**Dataset:** 90,189 mobile game players (Tactile Entertainment — *Cookie Cats*)  
**Tech Stack:** SQL (DuckDB), Python (`pandas`, `numpy`, `scipy`, `statsmodels`, `matplotlib`, `seaborn`)

---

## Executive Summary

Moving the first forced progression gate from **Level 30 (Control)** to **Level 40 (Variant)** caused a **statistically significant drop in 7-day player retention (-0.82 percentage points, or -4.31% relative)** with no offsetting improvement in 1-day retention or total game rounds played.

* **Primary Metric Lost:** 7-day retention fell from **19.02%** (`gate_30`) to **18.20%** (`gate_40`), $p = 0.00155$. Across 10,000 bootstrap resamples, **99.92%** showed `gate_40` underperforming `gate_30`.
* **Business Impact:** Rolling out `gate_40` would cost approximately **820 retained Day-7 players per 100,000 new installs**.
* **Data Integrity Caveat:** Traffic split showed a mild **Sample Ratio Mismatch (SRM)** (`49.56%` vs. `50.44%`, $p = 0.00861$) alongside a slight pre-treatment drop in players reaching Level 30. While the negative retention signal is strong, engineering should audit the assignment/logging pipeline before running follow-up tests.

---

## Key Experiment Results (Intent-to-Treat Population)

| Metric | Role | Control (`gate_30`) | Variant (`gate_40`) | Difference | 95% CI | Test & p-value | Verdict |
|---|---|---|---|---|---|---|---|
| **7-Day Retention** | Primary (OEC) | 19.02% | 18.20% | **-0.82 pp** (-4.31% rel.) | `[-1.33, -0.31] pp` | Two-prop Z-test ($p = 0.00155$) | **Stat. Sig. Loss** |
| **1-Day Retention** | Secondary | 44.82% | 44.23% | -0.59 pp (-1.32% rel.) | `[-1.24, +0.06] pp` | Two-prop Z-test ($p = 0.07441$) | Not Significant |
| **Mean Game Rounds** *(Excl. 1 Outlier)* | Guardrail | 51.34 | 51.30 | -0.04 rounds | — | Welch's t-test ($p = 0.9495$) | No Change |
| **Median Game Rounds** *(Excl. 1 Outlier)* | Guardrail | 17 | 16 | -1 round | — | Mann-Whitney U ($p = 0.0509$) | Borderline / Not Sig. |

---

## Experiment Design & Methodology

* **Hypothesis:** Moving the first forced break from Level 30 to Level 40 will alter 7-day retention by changing session pacing and player fatigue early in the lifecycle.
* **Metric Hierarchy:**
  * **Primary (OEC):** `retention_7` — gives players enough time to actually encounter the Level 30/40 gate.
  * **Secondary:** `retention_1` — monitors early onboarding friction.
  * **Guardrail:** `sum_gamerounds` — ensures total engagement depth over 14 days does not collapse.
* **Statistical Parameters:** Two-sided tests, $\alpha = 0.05$, Statistical Power ($1 - \beta$) = $80\%$. At ~44,700 users per arm, this test is powered to detect an MDE of **~0.74 pp** on 7-day retention.
* **SQL Staging & Non-Destructive Cleaning:** All integrity checks and outlier flags live in `sql/01_data_audit_and_staging.sql` (executed via DuckDB). Raw rows are preserved for unbiased **Intent-to-Treat (ITT)** evaluation while boolean flags enable transparent sensitivity checks.

---

## Data Integrity & Experiment Health Audit

Before evaluating winners, the raw experiment logs passed through four production-style validity audits:

1. **Schema & Assignment Integrity (Pass):** 90,189 unique `userid` rows with **0 duplicates**, **0 nulls**, **0 negative rounds**, and **0 users assigned to both variants**.
2. **Sample Ratio Mismatch (Warning):** Observed split was `44,700` (`gate_30`, 49.563%) vs. `45,489` (`gate_40`, 50.437%), yielding a Chi-squared goodness-of-fit **$p = 0.00861$** (below the standard `0.01` alert threshold). Furthermore, slightly fewer `gate_40` users reached Level 30 (`36.52%` vs. `37.26%`) despite experiencing identical gameplay prior to Round 30. In a live production environment, this triggers an engineering telemetry check.
3. **Extreme Bot/Bug Outlier (Flagged):** One user in `gate_30` logged **49,854 rounds** in 14 days (~148 rounds/hour). Removing this single record dropped `gate_30`'s raw mean from `52.46` to `51.34`, virtually matching `gate_40` (`51.30`, Welch $p = 0.9495$).
4. **Exposure Dilution (Documented):** Only **~37%** of players reached Level 30 within 14 days (and **3,994 players** played 0 rounds after installing). All primary tests retain the full ITT population to avoid post-treatment selection bias.

---

## Visual Findings

### 1. Game Rounds Distribution & Exposure Dilution
Over 60% of installs churn before ever reaching Round 30, creating strong right-skew and diluting the overall ITT effect size.

![Game Rounds Distribution](images/01_gamerounds_distribution.png)

### 2. Retention Impact (95% Confidence Intervals)
The 95% confidence interval for 1-day retention crosses zero (inconclusive), while 7-day retention sits entirely below zero (`[-1.33, -0.31] pp`), confirming a statistically significant decline.

![Retention Confidence Interval Forest Plot](images/02_retention_ci_forest_plot.png)

### 3. Bootstrap Validation on 7-Day Retention (10,000 Resamples)
Resampling confirms the analytical Z-test (`95% CI: [-1.32, -0.30] pp`), with **99.92%** of simulated runs showing lower retention under `gate_40`.

![Bootstrap 7-Day Retention Distribution](images/03_bootstrap_7d_retention.png)

### 4. Guardrail Sensitivity: Impact of One Extreme Outlier
Raw averages misleadingly suggest `gate_30` drives higher volume (`+1.16` rounds); excluding one anomalous 49,854-round account eliminates the gap completely.

![Outlier Sensitivity Bar Chart](images/04_outlier_sensitivity.png)

---

## Product Takeaways & Next Steps

* **Why Keeping an Earlier Gate Works (Hedonic Adaptation):** While delaying a friction gate intuitively feels player-friendly, forcing a brief pause earlier at Level 30 prevents marathon-session burnout, preserves game novelty, and encourages players to return on Day 7.
* **Recommended Actions:**
  1. **Keep the gate at Level 30** and reject the `gate_40` rollout.
  2. **Audit randomization/logging** with engineering to identify the root cause of the mild SRM ($p = 0.00861$) and the Level 30 reach gap.
  3. **Upgrade telemetry for V2 experiments:** Log **in-app purchase (IAP) revenue** and **exact gate-hit timestamps**. Because gates are also monetization triggers, a future test should confirm whether retention gains translate into higher LTV and enable clean triggered analysis on exposed players.

---

## Repository Structure

```text
cookie-cats-ab-test/
├── data/
│   └── cookie_cats.csv                    # Raw dataset (90,189 player records)
├── sql/
│   └── 01_data_audit_and_staging.sql      # Data quality audit, summary, & staging views
├── notebooks/
│   └── 02_ab_test_analysis.ipynb          # SRM check, MDE, Z-tests, bootstrap, & visuals
├── images/                                # Saved charts rendered in this readout
├── requirements.txt                       # Python dependencies
└── README.md                              # Executive readout (this file)
```

