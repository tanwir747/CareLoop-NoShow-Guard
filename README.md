# CareLoop Clinics — No-Show Guard

> **Submission note:** (https://github.com/tanwir747/CareLoop-NoShow-Guard)

## Project summary

- **Part 1 — Data foundation:** cleaned 1,020 raw appointment rows to **990 valid bookings**; 20 exact duplicates and 10 rows with unreadable appointment dates / missing status were removed. There are **218 no-shows (22.0%)**.
- **Part 2 — SQL evidence:** no-show rate is **22.02% overall**. Gomti Nagar Care Point has the highest clinic rate (**33.3%**) but only 90 bookings; the lead-time band **31+ days** has a **60.5%** no-show rate (26/43).
- **Part 3 — Risk model:** logistic regression won training-only cross-validation (**ROC-AUC 0.774**); threshold **0.35** was selected on out-of-fold training predictions and yielded test **ROC-AUC 0.789**, recall **0.571**, precision **0.571**, and 49 flagged bookings.
- **Part 4 — Call-centre notes:** `04_genai.ipynb` is prepared to classify the first 10 notes with Gemini JSON output and Pydantic validation. **Run it with your own runtime-only Gemini API key** to generate `notes_analysed.csv`, the prompt comparison, and the final reminder cross-tab. No Gemini response has been fabricated in this prepared package.

## Recommendation

Start with an evening-before call list based on the logistic-regression risk score at a provisional threshold of **0.35**: this catches more than half of test-set no-shows (recall **57.1%**) while flagging **49 of 198** test bookings. Add an earlier intervention for bookings made **31+ days** ahead, where **26 of 43 (60.5%)** were missed, and review the operational reasons at Gomti Nagar (**33.3%**, n=90) before applying clinic-wide policy because its sample is smaller. Hadapsar (**27.3%**, 39/143) and Malviya Nagar (**26.8%**, 38/142) are also priorities among clinics with at least 95 bookings. Use the call-centre notes to tailor interventions (reminder confirmation, transport support, fee discussion, illness rescheduling or work-friendly slots) only after the Gemini extraction has been run and checked. The threshold should ultimately be set against actual evening call capacity and the cost of an empty doctor slot.

## Key findings

### Part 1 — Cleaning and descriptive statistics

- CSV module: **988 accepted**, **32 rejected** (blank numeric fields fail conversion).
- Pandas: 1,020 → 1,000 after exact duplicate removal → **990** after invalid date / missing status removal.
- Invalid ages: **5**; median age used to fill 17 missing/invalid ages: **48**. Median distance: **8.25 km**.
- Distance outliers capped: **26**; fee outliers capped: **3**.
- Mean values for age, distance, fee and lead days: **48.17, 9.50, 635.71, 11.82**.
- **296 (29.9%)** bookings were made more than 14 days ahead; **53** distance values have |z| > 2.

### Part 2 — SQL clusters

Clinic rates (all clinics): Gomti Nagar 33.3% (90), Hadapsar 27.3% (143), Malviya Nagar 26.8% (142), Kothrud 22.5% (160), Vijay Nagar 20.8% (101), Edappally 16.2% (142), Sitabuldi 15.9% (82), Vaishali Nagar 13.8% (130).

Lead-time bands (appointments / no-shows / rate):
- 1–7 days: 390 / 63 / 16.2%
- 8–14 days: 304 / 53 / 17.4%
- 15–30 days: 253 / 76 / 30.0%
- 31+ days: 43 / 26 / 60.5%

Monthly no-show rates: Jan 24.8%, Feb 20.5%, Mar 20.4%, Apr 20.9%, May 23.7%, Jun 21.2%.

### Part 3 — Model choice

- Baseline always-attended accuracy: **0.7525** (149/198).
- Logistic regression test metrics at default 0.5: accuracy **0.788**, precision **0.630**, recall **0.347**, F1 **0.447**, ROC-AUC **0.789**.
- Full-depth tree: train accuracy 1.00 vs test 0.672 (overfitting); depth-3 tree test accuracy 0.778.
- Random forest test accuracy 0.747, recall 0.306, ROC-AUC 0.706.
- Training CV ROC-AUC: logistic regression **0.774**, depth-3 tree 0.678, random forest 0.747, tuned forest 0.767. Logistic regression wins.
- OOF training threshold 0.50: precision 0.575, recall 0.249, F1 0.347, 73 flagged. Threshold 0.35: precision 0.513, recall 0.467, F1 0.489, 154 flagged. Therefore 0.35 selected for higher F1 and recall.
- Final test at 0.35: precision 0.571, recall 0.571, 49 flagged, ROC-AUC 0.789.

The scaled reminder coefficient is approximately **−0.581**; exp(coefficient) ≈ **0.560** for a one-standard-deviation change. For the actual No→Yes change, exp(coefficient / SD) ≈ **0.309**. This is an observational association, not proof of causation.

### Part 4 — Complete after API execution

Run `04_genai.ipynb` to produce `notes_analysed.csv` and `notes_merged.csv`. The notebook:
1. skips blank N004 without an API call;
2. validates each nonblank response with Pydantic and checks the allowed root-cause list;
3. preserves the exact raw JSON response, including invalid replies;
4. compares the minimal V1 prompt with the CRAFT V2 prompt on N007 and N009; and
5. merges the extracted reasons to bookings and prints the `root_cause × reminder_sent` crosstab.

The first 10 notes include 9 nonblank notes, so the expected call count is 1 (Task 4.1) + 9 (Task 4.2) + 4 (Task 4.3) = 14 calls. If you reuse a previous V2 result, record the actual call count instead.

## Limitations

1. The 10 notes are an illustration and cannot establish clinic-wide reasons.
2. Cleaning medians, quartiles and outlier fences were calculated on all rows before the train/test split, allowing slight test-set influence.
3. The same patient can appear in both train and test; the split is random rather than past-to-future.
4. One random train/test split was used; a time-based validation would better represent deployment.
5. The threshold must be recalibrated to the front desk's actual evening call capacity.
6. Clinic-level sample sizes differ; rates at smaller clinics are less stable.
7. The data are observational; associations are not causes.

## Weather API note

Open-Meteo does not require an API key for the forecast endpoint used here; the authoring environment could not reach it. Accordingly, `clinics_enriched.csv` has blank `temp_c` values and the SQL uses `NULL`; no temperatures were invented. Run Task 1.5 in `01_ingest_clean.ipynb` from an internet-enabled Colab session. It retries each clinic once and replaces this file with actual API values when available.

## Run order

1. `01_ingest_clean.ipynb` — generates `rejected_rows.json`, `appointments_clean.csv`, `clinics_enriched.csv`, `load_data.sql`.
2. `02_queries.sql` — create/load MySQL 8 database and execute all Part 2 queries.
3. `03_model.ipynb` — generates `test_risk_scores.csv`.
4. `04_genai.ipynb` — generates `notes_analysed.csv` and `notes_merged.csv` after you enter a Gemini key privately at runtime when prompted with **API KEY needed**.

## Repository contents

- `01_ingest_clean.ipynb`
- `rejected_rows.json`
- `appointments_clean.csv`
- `clinics_enriched.csv`
- `load_data.sql`
- `02_queries.sql`
- `03_model.ipynb`
- `test_risk_scores.csv`
- `04_genai.ipynb`
- `data/appointments.csv`
- `data/clinics.csv`
- `data/followup_notes.csv`

Never commit your API key. In Colab, enter it with `input()` at runtime, clear the cell output, and search the notebook for the key's first characters before downloading.


## API key privacy

- Gemini: the notebook displays **API KEY needed** and accepts the key through a hidden password prompt at runtime. The key is not written into the notebook or output.
- Open-Meteo: no API key is required for the forecast endpoint used here.
- Never paste a real key into a notebook cell, README, CSV, GitHub issue, or commit.
