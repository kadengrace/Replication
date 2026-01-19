# Replication Package

## Saving for a Rainy Day: Experimental Evidence on Prize-Linked Saving and Financial Shocks

**Author:** Kaden Grace, University of Tennessee
**Contact:** grace@utk.edu

---

## Overview

This replication package contains all code and data necessary to replicate the tables and figures in the manuscript "Saving for a Rainy Day: Experimental Evidence on Prize-Linked Saving and Financial Shocks."

The analysis combines:
1. **Dynamic programming** (MATLAB) to solve for optimal consumption behavior
2. **Monte Carlo simulation** (MATLAB) to generate baseline predictions
3. **Statistical analysis** (Stata) to estimate treatment effects and generate figures

---

## Directory Structure

```
replication package/
├── README.md                          # This file
├── matlab/                            # MATLAB code and dependencies
│   ├── optimization_v5.m             # Main optimization script
│   ├── monte_carlo_v2.m              # Monte Carlo simulation
│   ├── compecon/                     # CompEcon Toolbox (required)
│   └── output/                       # Generated data files
│       └── cleanData.csv             # Main dataset with optimal benchmarks
│
├── stata/                            # Stata code and data
│   ├── do/
│   │   ├── analysis.do               # Main analysis script
│   │   └── README_for_analysis.txt   # Detailed execution instructions
│   └── data/
│       ├── questionnaires files/     # Post-experiment questionnaires (11 .xlsx files)
│       └── questionnaire.dta         # Consolidated questionnaire data
│
└── treatment tracker.xlsx            # Treatment assignment log
```

**Note:** The original experimental data files (*_subjects.xlsx) are located in:
`../../../ztree/subjects files/` (relative to the matlab directory)

---

## Software Requirements

### MATLAB
- **Version:** R2016b or later
- **Toolboxes:**
  - Statistics and Machine Learning Toolbox (required)
  - Parallel Computing Toolbox (optional, speeds up computation)
- **Third-party:** CompEcon Toolbox (included in `./matlab/compecon/`)

### Stata
- **Version:** 16 or later
- **User-written packages:**
  ```stata
  ssc install reghdfe
  ssc install coefplot
  ssc install estout
  ```

---

## Replication Instructions

### IMPORTANT: Setup Before Running

**You MUST update the root directory path** in `stata/do/analysis.do` (line 41):

```stata
global root "C:/Users/Kaden/Desktop/Research/plsa"
```

Change this to the absolute path where your `plsa` folder is located.

---

### Step 1: Run MATLAB Scripts

Navigate to the `matlab/` directory and run the following scripts in MATLAB:

#### 1a. Optimization Script
```matlab
run optimization_v5.m
```
- **Purpose:** Solves the dynamic programming problem for all experimental treatments
- **Runtime:** 2-5 minutes (depending on system)
- **Output:** `./output/cleanData.csv` (3,140 observations with optimal benchmarks)

#### 1b. Monte Carlo Simulation
```matlab
run monte_carlo_v2.m
```
- **Purpose:** Generates baseline predictions via Monte Carlo simulation (10,000 simulations)
- **Runtime:** 1-2 minutes
- **Outputs:** 3 PDF figures saved to `../../figures/`:
  - `earningsDistribution.pdf`
  - `predictedConsumptionAndAssets.pdf`
  - `predictedMpc.pdf`

---

### Step 2: Run Stata Analysis

Navigate to the `stata/do/` directory and run:

```stata
do analysis.do
```

- **Purpose:** Complete statistical analysis pipeline
- **Runtime:** 5-10 minutes
- **Outputs:**
  - **21 LaTeX tables** saved to `../../tables/`
  - **13 PDF figures** saved to `../../figures/`

---

## Output Files

### Figures (16 total)

**MATLAB-generated (3):**
- `earningsDistribution.pdf` - Distribution of optimal earnings (no PLSA)
- `predictedConsumptionAndAssets.pdf` - Predicted time paths
- `predictedMpc.pdf` - Predicted marginal propensity to consume

**Stata-generated (13):**
- `bankAccountByRiskBarGraph.pdf` - Bank account savings by risk type
- `totalSaveByRiskBarGraph.pdf` - Total savings by risk type
- `plsaSaveByRiskBarGraph.pdf` - PLSA savings by risk type
- `totalEarnByRiskBarGraph.pdf` - Earnings by risk type
- `expenseFrequency.pdf` - Distribution of shock timing
- `eventStudyAssets.pdf` - Event study: Assets around shock
- `eventStudyOptimality.pdf` - Event study: Optimality around shock
- `AppendixNoControlseventStudyAssets.pdf` - Robustness: No controls
- `AppendixFirstSequenceOnlyeventStudyAssets.pdf` - Robustness: First game only
- `AppendixSecondSequenceOnlyeventStudyAssets.pdf` - Robustness: Second game only
- `AppendixNoControlseventStudyOptimality.pdf` - Robustness: No controls
- `AppendixFirstSequenceOnlyeventStudyOptimality.pdf` - Robustness: First game only
- `AppendixSecondSequenceOnlyeventStudyOptimality.pdf` - Robustness: Second game only

### Tables (21 total)

**Main Results:**
- `TableSummaryStats.tex` - Summary statistics
- `TableAbsMpcError.tex` - Treatment effects on absolute MPC error
- `TableBankAccountEffect.tex` - Treatment effects on bank account savings
- `TableEarningsEffect.tex` - Treatment effects on earnings

**Heterogeneity by Risk Aversion:**
- `TableBankAccountEffectRisk.tex` - Bank account by risk type
- `TableTotalSavingsEffectRisk.tex` - Total savings by risk type
- `TableEarningsEffectRisk.tex` - Earnings by risk type
- `TableAbsMpcErrorEffectRisk.tex` - MPC error by risk type
- `TableBorrowEffectRisk.tex` - Borrowing probability by risk type

**Robustness Checks (Appendix):**
- 3 versions of each main table:
  - `AppendixNoControls[Table].tex` - Specifications without control variables
  - `AppendixFirstSequenceOnly[Table].tex` - First game only
  - `AppendixSecondSequenceOnly[Table].tex` - Second game only

---

## Data Description

### Experimental Data

**Sample:**
- 11 experimental sessions (April - October 2024)
- 157 unique participants
- 3,140 participant-period observations (157 participants × 20 periods)

**Experimental Design:**
- Within-subjects design: Each participant experiences all treatments
- Two 10-period games per participant
- Fixed income: 20 tokens per period
- Interest rate: 16% per period
- Financial shock: 60 tokens with 10% probability
- Three treatments:
  - Treatment 4: Control (no PLSA)
  - Treatment 5: High Prize PLSA (120 tokens)
  - Treatment 6: Low Prize PLSA (60 tokens)

### Data Files

**Raw Experimental Data (11 files):**
- `../../../ztree/subjects files/YYMMDD_HHMM_1_subjects.xlsx`
- Contains period-by-period decisions: consumption, savings, PLSA investment

**Questionnaire Data (11 files):**
- `stata/data/questionnaires files/YYMMDD_HHMM_questionnaires.xlsx`
- Contains demographics, risk preferences (Holt-Laury task), financial background

**Processed Data:**
- `matlab/output/cleanData.csv` - Main analysis dataset with optimal benchmarks
- `stata/data/questionnaire.dta` - Consolidated questionnaire data
- `stata/data/subjects.dta` - Final Stata dataset

---

## Key Variables

### Outcome Variables
- `absMpcError` - Absolute deviation from optimal MPC (primary outcome)
- `assets` - Token holdings at beginning of period
- `totalEarn` - Total earnings from 10-period game
- `borrow` - Binary indicator for negative assets when shocked

### Treatment Variables
- `anyPls` - Any PLSA treatment (vs. control)
- `highPrize` - High Prize PLSA (120 tokens)
- `lowPrize` - Low Prize PLSA (60 tokens)

### Control Variables
- `female` - Female indicator
- `high_income` - Income > $20k indicator
- `upperclassman` - Junior/Senior indicator
- `second` - Second game indicator

### Optimal Benchmarks (from MATLAB)
- `optimal_consume` - Optimal consumption level
- `optimal_mpc` - Optimal marginal propensity to consume
- `optimal_earnings` - Maximum possible earnings given shock sequence

---

## Computational Notes

### Memory Requirements
- MATLAB optimization: ~2-4 GB RAM
- Stata analysis: ~1-2 GB RAM
- Total disk space: ~50 MB for all outputs

### Parallel Processing
- MATLAB scripts use `parfor` loops for parallel processing
- Performance improvement depends on number of CPU cores
- Can be disabled if memory constrained (replace `parfor` with `for`)

### Execution Time (approximate)
- MATLAB optimization: 2-5 minutes
- MATLAB Monte Carlo: 1-2 minutes
- Stata analysis: 5-10 minutes
- **Total:** ~10-20 minutes

---

## Troubleshooting

### MATLAB Issues

**"Undefined function or variable 'ddpsolve'"**
- Ensure CompEcon toolbox is in the MATLAB path
- Check that `compecon/` directory exists in `matlab/`

**"Out of memory"**
- Close other applications
- Reduce parallel workers: Edit parfor settings
- Disable parallel processing if necessary

### Stata Issues

**"unrecognized command: reghdfe"**
- Install required packages:
  ```stata
  ssc install reghdfe
  ssc install coefplot
  ssc install estout
  ```

**"file not found"**
- Verify the `$root` global path is set correctly in `analysis.do`
- Check that all data files are in expected directories

**"insufficient memory"**
- Increase Stata memory allocation:
  ```stata
  set max_memory 4g
  ```

---

## Citation

If you use this replication package, please cite:

```
Grace, Kaden. "Saving for a Rainy Day: Experimental Evidence on
Prize-Linked Saving and Financial Shocks." Working Paper,
University of Tennessee, 2025.
```

---

## License

This replication package is provided for academic research purposes. Please cite the paper if you use any part of this package in your research.

---

## Contact

For questions, issues, or clarifications about this replication package:

**Kaden Grace**
Department of Economics
University of Tennessee
Email: grace@utk.edu

---

## Acknowledgments

This research was approved by the University of Tennessee Institutional Review Board (IRB). The CompEcon Toolbox was developed by Paul L. Fackler and Mario J. Miranda.

---

*Last Updated: January 2026*
