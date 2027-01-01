# Customer Churn Prediction & Revenue-at-Risk Analytics

End-to-end churn prediction project on the **UCI Online Retail II** dataset (UK online gift retailer, Dec 2009 – Dec 2011), built with **DuckDB SQL**, **scikit-learn**, **LightGBM**, and **SHAP**.

> **Headline result:** On a strict out-of-time holdout (`2011-09-10`, *n* = 2,509 active customers, 35.8% churn), multi-cutoff **LightGBM** achieves **`0.7615` ROC-AUC** / **`0.6058` PR-AUC** (vs. `0.6385` / `0.4877` for a `recency`-only rule). Ranking the Top 20% outreach budget by **expected value at risk (`churn_prob × historical_spend`)** captures **£680,718 (48.3%)** of all churned customers' historical spend — **3.2× more** than targeting by churn probability alone (£212,697 / 15.1%).

---

## Project structure

```text
churn-analytics/
├── images/
│   ├── cohort_heatmap.png      # Monthly cohort retention heatmap (Step 2)
│   ├── model_evaluation.png    # Holdout ROC, PR, and calibration curves (Step 5)
│   ├── targeting_lift.png      # Cumulative gains: churners vs. £ value captured
│   ├── shap_summary.png        # Global SHAP beeswarm on 2011-09-10 holdout
│   └── shap_waterfall.png      # Individual high value-at-risk customer explanation
├── notebooks/
│   ├── 01_eda.ipynb            # Raw audit, cleaning pipeline, cancellation matching
│   ├── 02_cohort.ipynb         # Cohort retention analysis, churn definition & leak fix
│   └── 03_model.ipynb          # Feature checks, single-/multi-cutoff modeling, £ impact & SHAP
├── sql/
│   ├── cohort.sql              # Monthly cohort retention query (DuckDB)
│   ├── features.sql            # Cutoff-aware RFM, cadence & cancellation features
│   └── labels.sql              # Cutoff-aware churn label query (N1=150, N2=90)
├── .gitignore                  # Excludes raw UCI data/ and .venv/
└── requirements.txt            # Pinned Python environment
```

---

## Key methodology & engineering decisions

1. **Data cleaning & cancellation matching** ([01_eda.ipynb](notebooks/01_eda.ipynb))
   * **1,067,371 raw rows → 770,593 clean purchases (72.2% kept)**, verified to exact net revenue **£15,983,754.99** two independent ways.
   * Removed **34,335 exact duplicates** (22,523 from the 1–9 Dec 2010 sheet overlap + 11,812 within-sheet double entries), **235,151 missing-`CustomerID` rows** (15.15% of positive revenue), **18,390 cancellation rows** (£1.08M, 6.36% of gross sales), **70 non-positive prices**, and **2,848 non-product codes**.
   * Matched **6,107 cancellations** back to **5,984 original purchases** (£541,848 — 50% of cancelled value), preventing reversed mega-orders (like the cancelled 80,995-unit / ~£168k order) from distorting spend.

2. **Cohort analysis & leakage-free churn definition** ([02_cohort.ipynb](notebooks/02_cohort.ipynb), [cohort.sql](sql/cohort.sql), [labels.sql](sql/labels.sql))
   * **Left-censoring:** Dec 2009 retains 33–50% because it includes pre-existing customers and is excluded from cross-cohort comparisons.
   * **Seasonality:** Retention peaks in Oct–Nov (~23–28%) and drops in Jan–Feb (~11–12%), driving large swings in 90-day churn rate across the year (e.g., `49.6%` in Jun–Sep vs. `35.8%` in Sep–Dec across *both* 2010 and 2011).
   * **Churn label:** Active customers (`N1 = 150` days since last purchase) who make **no** non-cancelled purchase in the next `N2 = 90` days.
   * **Cancellation-date leak fix:** Purchases whose matching cancellation occurred *after* a cutoff are kept visible at that cutoff so future cancellations never leak into eligibility or features.

![Monthly Cohort Retention Heatmap](images/cohort_heatmap.png)

3. **Features & validation** ([features.sql](sql/features.sql), [03_model.ipynb](notebooks/03_model.ipynb))
   * **9 cutoff-aware features:** `recency`, `frequency`, `tenure`, `monetary`, `avg_gap_days`, `n_products`, `avg_order_value`, `spend_last_90`, `cancel_rate`.
   * **Single-cutoff baseline** (`2011-06-12`, 2,504 rows, `StratifiedKFold`) vs. **multi-cutoff training** (5 historical snapshots: `2010-05-01`, `2010-08-01`, `2010-11-01`, `2011-02-01`, `2011-05-01` — **13,568 rows**, **4,786 unique customers**, `StratifiedGroupKFold` grouped by `CustomerID`).
   * Strict untouched out-of-time holdout: **`2011-09-10`** (2,509 customers, **35.8%** churn).

---

## Results on untouched holdout (`2011-09-10`)

| Model | Training data | `ROC-AUC` | `PR-AUC` (base `0.3579`) | `Log Loss` | `Brier` | `Prec@20%` | `Lift@20%` |
|---|---|---:|---:|---:|---:|---:|---:|
| Recency-only | Single cutoff (`2011-06-12`) | `0.6385` | `0.4877` | `0.6749` | `0.2403` | `0.5349` | `1.49x` |
| Logistic Regression | Single cutoff (`2011-06-12`) | `0.7567` | `0.6008` | `0.6019` | `0.2087` | `0.6587` | `1.84x` |
| Logistic Regression | Multi-cutoff (5 snapshots) | `0.7603` | `0.6035` | `0.5865` | `0.2025` | **`0.6707`** | **`1.87x`** |
| **LightGBM** | **Multi-cutoff (5 snapshots)** | **`0.7615`** | **`0.6058`** | **`0.5660`** | **`0.1954`** | `0.6627` | `1.85x` |

![Holdout Evaluation and Calibration Curves](images/model_evaluation.png)

*Every model predicts slightly higher churn than observed on `2011-09-10` (calibration curve below the diagonal) because average training churn (~48–50%) exceeds Q4's lower `35.8%` churn rate.*

---

## Business impact: revenue at risk (£)

Active base on `2011-09-10`: **£10,729,016** historical net spend (**£1,408,539 / 13.1%** from customers who actually churned).

| Top-20% targeting strategy (`n = 501`) | Churners caught | `Prec@20%` | `Lift` | Churned £ captured | % of churned £ |
|---|---:|---:|---:|---:|---:|
| Random 20% baseline | 180 | `0.3579` | `1.00x` | £281,708 | 20.0% |
| Highest `recency` | 269 | `0.5369` | `1.50x` | £339,283 | 24.1% |
| Highest `churn_prob` (LightGBM) | **332** | **`0.6627`** | **`1.85x`** | £212,697 | 15.1% |
| **Highest `value_at_risk` (`p × spend`)** | 145 | `0.2894` | `0.81x` | **£680,718** | **48.3%** |

![Cumulative Gains Curves](images/targeting_lift.png)

| Risk tier (`churn_prob`) | Customers (% base) | Avg pred prob | Actual churn | Avg spend | Churned spend | Recommended action |
|---|---:|---:|---:|---:|---:|---|
| Low (`< 0.35`) | 843 (33.6%) | `0.170` | `11.0%` | £9,946 | £457,098 | Protect VIP wholesalers; monitor `value_at_risk` |
| Medium (`0.35–0.65`) | 1,063 (42.4%) | `0.500` | `40.1%` | £1,849 | £703,366 | Prioritize personal outreach for top-spend accounts |
| High (`≥ 0.65`) | 603 (24.0%) | `0.741` | `62.9%` | £629 | £248,074 | Low-cost automated win-back emails/vouchers |

---

## Model explainability (SHAP)

Top global drivers on `2011-09-10` (mean `|SHAP|`): **`avg_gap_days` (`0.430`)**, **`frequency` (`0.380`)**, **`recency` (`0.249`)**, **`spend_last_90` (`0.209`)**, and **`monetary` (`0.142`)**, followed by `n_products` (`0.085`), `tenure` (`0.072`), `cancel_rate` (`0.052`), and `avg_order_value` (`0.038`).

![SHAP Summary Beeswarm](images/shap_summary.png)

Example individual explanation — **Customer `15098`** (high value-at-risk actual churner, `£39,620` historical spend, predicted `p = 0.80`):

![SHAP Waterfall Example](images/shap_waterfall.png)

---

## How to reproduce

1. **Create environment & install dependencies**
   ```powershell
   python -m venv .venv
   .venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```
2. **Download the raw dataset**
   * Place the [UCI Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii) Excel file at `data/online_retail_II.xlsx` (`data/` is git-ignored).
3. **Run notebooks in order**
   1. `notebooks/01_eda.ipynb` — converts Excel → Parquet, cleans & matches cancellations.
   2. `notebooks/02_cohort.ipynb` — generates cohort heatmap and verifies churn labels.
   3. `notebooks/03_model.ipynb` — trains single- and multi-cutoff models, runs holdout comparison, revenue-at-risk analysis, and SHAP plots.

---

## Limitations & future work

* **Seasonal calibration shift:** Adding cyclical calendar features (`cutoff_month` sin/cos) or calibrating per season would better align predicted probabilities in Q4 and Jan–Feb.
* **Historical spend ≠ future CLV:** `value_at_risk` multiplies churn probability by *historical* net spend; a probabilistic CLV model (e.g., BG/NBD + Gamma-Gamma) would estimate expected *future* spend.
* **Guest checkouts excluded:** Missing-`CustomerID` transactions (15.15% of gross revenue, varying 14–38% by month) cannot be tracked across purchases.
* **Possible next extensions:** ratio features (`recency / avg_gap_days`, `spend_last_90 / monetary`), stronger LightGBM regularization (to narrow the CV train–val gap `0.8036` vs. `0.7465`), and an interactive Streamlit dashboard.
