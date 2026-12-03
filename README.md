# Cookie Cats A/B Test: Gate Placement Impact on Player Retention

**Status:** In Progress  
**Decision:** `[Pending — Ship / Do Not Ship]`  
**Stack:** SQL (DuckDB), Python (`pandas`, `scipy`, `statsmodels`, `matplotlib`, `seaborn`)

---

## Executive Summary
An end-to-end experimentation analysis evaluating whether moving the first in-game progression gate in *Cookie Cats* from **Level 30 (Control)** to **Level 40 (Variant)** improves player retention across 90,189 users.

### Key Results
| Metric | Control (`gate_30`) | Variant (`gate_40`) | Abs. Diff | 95% CI | p-value | Verdict |
|---|---|---|---|---|---|---|
| **7-Day Retention (Primary)** | `TBD` | `TBD` | `TBD` | `TBD` | `TBD` | `TBD` |
| **1-Day Retention (Secondary)** | `TBD` | `TBD` | `TBD` | `TBD` | `TBD` | `TBD` |
| **Game Rounds (Guardrail)** | `TBD` | `TBD` | `TBD` | `TBD` | `TBD` | `TBD` |

---

## Repository Structure
* `sql/01_data_audit_and_staging.sql` — Data integrity checks, outlier flags, and non-destructive staging view.
* `notebooks/02_ab_test_analysis.ipynb` — Power audit, SRM check, Z-tests, 10,000-iteration bootstrapping, and Mann-Whitney U tests.
* `images/` — Visual readouts (distribution skew, 95% CI forest plot, bootstrap density, outlier sensitivity).

