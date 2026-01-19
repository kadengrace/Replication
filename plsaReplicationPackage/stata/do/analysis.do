/*==============================================================================
  PRIZE-LINKED SAVINGS AND FINANCIAL SHOCKS: STATISTICAL ANALYSIS

  Author: Kaden Grace, University of Tennessee Knoxville
  Last Updated: January 2026

  PURPOSE:
  This file performs the complete statistical analysis for the prize-linked
  savings account (PLSA) experiment. It generates all tables and figures
  included in the manuscript and appendix.

  OVERVIEW:
  The analysis proceeds through the following stages:
  1. Data Import and Preparation
  2. Variable Construction
  3. Event Study Setup
  4. Main Analysis (Tables and Figures)
  5. Robustness Checks (Appendix)

  DATA SOURCES:
  - Primary experimental data: clean_data.csv (from MATLAB optimization)
  - Questionnaire data: Multiple Excel files from experimental sessions

  OUTPUTS:
  - 21 regression tables (.tex format)
  - 13 figures (.pdf format)

  REQUIREMENTS:
  - Stata package: reghdfe (for high-dimensional fixed effects)
  - All file paths are relative to $root global variable
==============================================================================*/

/*==============================================================================
  ENVIRONMENT SETUP
==============================================================================*/

clear all
set more off
graph set window fontface "Times New Roman"

// Set root directory (modify this path for your system)
global root "C:/Users/Kaden/Desktop/Research/plsa"

/*==============================================================================
  SECTION 1: DATA IMPORT AND PREPARATION
==============================================================================*/

// Import primary experimental data from MATLAB
import delimited using "$root/code/matlab/output/clean_data.csv", case(preserve) clear

/*------------------------------------------------------------------------------
  1.1: Session Identification and Mapping
------------------------------------------------------------------------------*/

// Map session timestamps to sequential session numbers
// The experiment was conducted across 11 sessions between April and October 2024
gen SessionNumber = .
replace SessionNumber = 1 if SessionID == "240424_1220"  // April 24, 2024 (24 participants)
replace SessionNumber = 2 if SessionID == "240503_0958"  // May 3, 2024 AM (24 participants)
replace SessionNumber = 3 if SessionID == "240503_1240"  // May 3, 2024 PM (19 participants)
replace SessionNumber = 4 if SessionID == "240503_1441"  // May 3, 2024 Eve (6 participants)
replace SessionNumber = 5 if SessionID == "240508_1011"  // May 8, 2024 (17 participants)
replace SessionNumber = 6 if SessionID == "240918_1345"  // September 18, 2024 (15 participants)
replace SessionNumber = 7 if SessionID == "240920_0936"  // September 20, 2024 AM (7 participants)
replace SessionNumber = 8 if SessionID == "240920_1047"  // September 20, 2024 PM (3 participants)
replace SessionNumber = 9 if SessionID == "241002_1409"  // October 2, 2024 PM (16 participants)
replace SessionNumber = 10 if SessionID == "241002_1555" // October 2, 2024 Eve (8 participants)
replace SessionNumber = 11 if SessionID == "241004_1013" // October 4, 2024 (final session)

/*------------------------------------------------------------------------------
  1.2: Unique Participant ID Construction
------------------------------------------------------------------------------*/

// Subject IDs restart at 1 within each session
// Create unique IDs by adding cumulative participant counts from previous sessions
gen UniqueID = Subject

replace UniqueID = UniqueID + 24 if SessionNumber >= 2   // Add session 1 participants
replace UniqueID = UniqueID + 24 if SessionNumber >= 3   // Add session 2 participants
replace UniqueID = UniqueID + 19 if SessionNumber >= 4   // Add session 3 participants
replace UniqueID = UniqueID + 6 if SessionNumber >= 5    // Add session 4 participants
replace UniqueID = UniqueID + 17 if SessionNumber >= 6   // Add session 5 participants
replace UniqueID = UniqueID + 15 if SessionNumber >= 7   // Add session 6 participants
replace UniqueID = UniqueID + 7 if SessionNumber >= 8    // Add session 7 participants
replace UniqueID = UniqueID + 3 if SessionNumber >= 9    // Add session 8 participants
replace UniqueID = UniqueID + 16 if SessionNumber >= 10  // Add session 9 participants
replace UniqueID = UniqueID + 8 if SessionNumber == 11   // Add session 10 participants

// Set up panel data structure
rename original_Period originalPeriod
xtset UniqueID originalPeriod, delta(1)

/*------------------------------------------------------------------------------
  1.3: Questionnaire Data Import and Merging
------------------------------------------------------------------------------*/

// Import and merge post-experiment questionnaire data
preserve
clear all

// Define list of questionnaire files (one per experimental session)
local files "240424_1300_questionnaires 240503_0958_questionnaires 240503_1240_questionnaires 240503_1441_questionnaires 240508_1011_questionnaires 240918_1345_questionnaires 240920_0936_questionnaires 240920_1047_questionnaires 241002_1409_questionnaires 241002_1555_questionnaires 241004_1013_questionnaires"

// Convert Excel files to Stata format
foreach file in `files' {
    capture import excel "$root/code/stata/data/questionnaires files/`file'", firstrow clear
    if _rc == 0 {
        save "$root/code/stata/data/questionnaires files/`file'.dta", replace
    }
}

// Combine all questionnaire files
use "$root/code/stata/data/questionnaires files/240424_1300_questionnaires.dta", clear

local files "240503_0958_questionnaires 240503_1240_questionnaires 240503_1441_questionnaires 240508_1011_questionnaires 240918_1345_questionnaires 240920_0936_questionnaires 240920_1047_questionnaires 241002_1409_questionnaires 241002_1555_questionnaires 241004_1013_questionnaires"

foreach file in `files' {
    append using "../data/questionnaires files/`file'.dta", force
}

// Clean and standardize variable names
rename income question_income
rename expense question_expense
replace SessionID = "240424_1220" if SessionID == "240424_1300"  // Fix timestamp mismatch

save "$root/code/stata/data/questionnaire.dta", replace

restore

// Merge questionnaire data with experimental data
merge m:1 SessionID Subject using "$root/code/stata/data/questionnaire.dta"
drop if _merge == 2  // Drop questionnaire-only observations
drop _merge

/*==============================================================================
  SECTION 2: VARIABLE CONSTRUCTION
==============================================================================*/

/*------------------------------------------------------------------------------
  2.1: Treatment Variables
------------------------------------------------------------------------------*/

// Experimental design: Within-subjects with three treatments
// Treatment 1: Control (no PLSA)
// Treatment 5: High Prize PLSA (prize = 6× income = 120 tokens)
// Treatment 6: Low Prize PLSA (prize = 3× income = 60 tokens)

gen lowPrize = (Treatment == 6)                      // Low Prize PLSA indicator
gen highPrize = (Treatment == 5)                     // High Prize PLSA indicator
gen anyPls = (Treatment == 6) | (Treatment == 5)     // Any PLSA indicator

/*------------------------------------------------------------------------------
  2.2: Temporal Structure Variables
------------------------------------------------------------------------------*/

// Each participant plays two 10-period games in a single session
gen second = (originalPeriod > 10)  // Second game indicator

/*------------------------------------------------------------------------------
  2.3: Demographic Variables
------------------------------------------------------------------------------*/

// Binary demographic indicators
gen female = (sex == "Female")

// Construct control variables from questionnaire responses
tab question_income, gen(question_income)
gen high_income = (question_income3 == 1) | (question_income4 == 1) | ///
                  (question_income5 == 1) | (question_income7 == 1)

tab student, gen(student)
gen upperclassman = (student2 == 1) | (student3 == 1) | (student4 == 1)

tab GPA, gen(gpa)
gen high_GPA = (gpa3 == 1) | (gpa4 == 1)

// Define control variables global
global controls "female high_income upperclassman"

/*------------------------------------------------------------------------------
  2.4: Risk Aversion Measures
------------------------------------------------------------------------------*/

// Risk aversion measured via Holt-Laury lottery choice task
// risk_aversion = number of safe choices (ranges 0-10)
gen risk_aversion = Risk11 + Risk12 + Risk13 + Risk14 + Risk15 + ///
                    Risk16 + Risk17 + Risk18 + Risk19 + Risk110

// Classify participants by risk preferences
gen risk_seeking = (risk_aversion < 4)
gen risk_neutral = (risk_aversion == 4)
gen risk_averse = (risk_aversion >= 5) & (risk_aversion < 8)
gen very_risk_averse = (risk_aversion >= 8)

// Create broad risk categories for heterogeneity analysis
gen broadly_risk_averse = risk_averse + very_risk_averse
gen broadly_not_risk_averse = risk_seeking + risk_neutral

// Categorical risk variable for figures
gen riskAversionCategory = .
replace riskAversionCategory = 0 if risk_seeking == 1
replace riskAversionCategory = 1 if risk_neutral == 1
replace riskAversionCategory = 2 if risk_averse == 1
replace riskAversionCategory = 3 if very_risk_averse == 1

/*------------------------------------------------------------------------------
  2.5: Outcome Variables
------------------------------------------------------------------------------*/

// Consumption behavior measures
rename optimal_consume optimalConsume
gen consumptionError = consume - optimalConsume

// Marginal propensity to consume (MPC) measures
rename observed_mpc observedMpc
rename optimal_mpc optimalMpc
gen mpcError = observedMpc - optimalMpc
gen absMpcError = abs(mpcError)  // Primary outcome variable

// Earnings and welfare measures
rename optimal_earnings optimalEarnings

// Extract total earnings for each 10-period game
gen totalEarn = .

// First game earnings (from Exp2Earn at period 10)
bysort UniqueID (Period): replace totalEarn = Exp2Earn if Period == 10 & second == 0
bysort UniqueID: egen totalEarn0 = max(totalEarn) if second == 0
replace totalEarn = totalEarn0 if second == 0
drop totalEarn0

// Second game earnings (from Exp3Earn at period 10)
bysort UniqueID (Period): replace totalEarn = Exp3Earn if Period == 10 & second == 1
bysort UniqueID: egen totalEarn1 = max(totalEarn) if second == 1
replace totalEarn = totalEarn1 if second == 1
drop totalEarn1

// Welfare loss from suboptimal behavior
gen welfareLoss = optimalEarnings - totalEarn

// Total savings variable (bank account + PLSA)
gen totalSave = save + invest

/*==============================================================================
  SECTION 3: EVENT STUDY SETUP
==============================================================================*/

/*------------------------------------------------------------------------------
  3.1: Shock Timing Variables
------------------------------------------------------------------------------*/

// Adjust shock timing (lag by one period for proper event study)
xtset UniqueID originalPeriod
gen shockedThisPeriod = L.incurexpense
replace shockedThisPeriod = 0 if shockedThisPeriod == .
replace incurexpense = shockedThisPeriod
drop shockedThisPeriod

// Borrowing indicator (negative assets when shocked)
gen borrow = (incurexpense == 1 & assets < 0)

// Identify first shock in each game
gen periodShocked = Period if incurexpense == 1
bysort UniqueID Treatment: egen first_shock = min(periodShocked)
gen firstPeriodShocked = first_shock if !missing(first_shock)
drop first_shock

// Construct periods-since-shock variable
sort UniqueID Treatment Period
bysort UniqueID Treatment: gen already_shocked = (Period >= firstPeriodShocked)
bysort UniqueID Treatment: gen periods_since_shock = Period - firstPeriodShocked

/*------------------------------------------------------------------------------
  3.2: Event Study Lead/Lag Variables
------------------------------------------------------------------------------*/

// Create lead/lag indicators for event study
tab periods_since_shock, gen(leadlag)

// Prize level categorical variable
gen prizeLevel = .
replace prizeLevel = 0 if anyPls == 0
replace prizeLevel = 1 if lowPrize == 1
replace prizeLevel = 2 if highPrize == 1

gen noPrize = (prizeLevel == 0)

// Generate treatment × lead/lag interactions for High Prize PLSA
gen highPrizeLead9 = highPrize * leadlag1
gen highPrizeLead8 = highPrize * leadlag2
gen highPrizeLead7 = highPrize * leadlag3
gen highPrizeLead6 = highPrize * leadlag4
gen highPrizeLead5 = highPrize * leadlag5
gen highPrizeLead4 = highPrize * leadlag6
gen highPrizeLead3 = highPrize * leadlag7
gen highPrizeLead2 = highPrize * leadlag8
gen highPrizeLead1 = highPrize * leadlag9
gen highPrizeLead0 = highPrize * leadlag10
gen highPrizeLag1 = highPrize * leadlag11
gen highPrizeLag2 = highPrize * leadlag12
gen highPrizeLag3 = highPrize * leadlag13
gen highPrizeLag4 = highPrize * leadlag14
gen highPrizeLag5 = highPrize * leadlag15
gen highPrizeLag6 = highPrize * leadlag16
gen highPrizeLag7 = highPrize * leadlag17
gen highPrizeLag8 = highPrize * leadlag18
gen highPrizeLag9 = highPrize * leadlag19

// Generate treatment × lead/lag interactions for Low Prize PLSA
gen lowPrizeLead9 = lowPrize * leadlag1
gen lowPrizeLead8 = lowPrize * leadlag2
gen lowPrizeLead7 = lowPrize * leadlag3
gen lowPrizeLead6 = lowPrize * leadlag4
gen lowPrizeLead5 = lowPrize * leadlag5
gen lowPrizeLead4 = lowPrize * leadlag6
gen lowPrizeLead3 = lowPrize * leadlag7
gen lowPrizeLead2 = lowPrize * leadlag8
gen lowPrizeLead1 = lowPrize * leadlag9
gen lowPrizeLead0 = lowPrize * leadlag10
gen lowPrizeLag1 = lowPrize * leadlag11
gen lowPrizeLag2 = lowPrize * leadlag12
gen lowPrizeLag3 = lowPrize * leadlag13
gen lowPrizeLag4 = lowPrize * leadlag14
gen lowPrizeLag5 = lowPrize * leadlag15
gen lowPrizeLag6 = lowPrize * leadlag16
gen lowPrizeLag7 = lowPrize * leadlag17
gen lowPrizeLag8 = lowPrize * leadlag18
gen lowPrizeLag9 = lowPrize * leadlag19

// Generate treatment × lead/lag interactions for No PLSA
gen noPrizeLead9 = noPrize * leadlag1
gen noPrizeLead8 = noPrize * leadlag2
gen noPrizeLead7 = noPrize * leadlag3
gen noPrizeLead6 = noPrize * leadlag4
gen noPrizeLead5 = noPrize * leadlag5
gen noPrizeLead4 = noPrize * leadlag6
gen noPrizeLead3 = noPrize * leadlag7
gen noPrizeLead2 = noPrize * leadlag8
gen noPrizeLead1 = noPrize * leadlag9
gen noPrizeLead0 = noPrize * leadlag10
gen noPrizeLag1 = noPrize * leadlag11
gen noPrizeLag2 = noPrize * leadlag12
gen noPrizeLag3 = noPrize * leadlag13
gen noPrizeLag4 = noPrize * leadlag14
gen noPrizeLag5 = noPrize * leadlag15
gen noPrizeLag6 = noPrize * leadlag16
gen noPrizeLag7 = noPrize * leadlag17
gen noPrizeLag8 = noPrize * leadlag18
gen noPrizeLag9 = noPrize * leadlag19

// Create period fixed effects
tab Period, gen(period)

// Define globals for event study regressions
// Note: omit Lead1 (t=-1) as reference period
global highPrizeLeadLag "highPrizeLead9 highPrizeLead8 highPrizeLead7 highPrizeLead6 highPrizeLead5 highPrizeLead4 highPrizeLead3 highPrizeLead2 highPrizeLead0 highPrizeLag1 highPrizeLag2 highPrizeLag3 highPrizeLag4 highPrizeLag5 highPrizeLag6 highPrizeLag7 highPrizeLag8 highPrizeLag9"

global lowPrizeLeadLag "lowPrizeLead9 lowPrizeLead8 lowPrizeLead7 lowPrizeLead6 lowPrizeLead5 lowPrizeLead4 lowPrizeLead3 lowPrizeLead2 lowPrizeLead0 lowPrizeLag1 lowPrizeLag2 lowPrizeLag3 lowPrizeLag4 lowPrizeLag5 lowPrizeLag6 lowPrizeLag7 lowPrizeLag8 lowPrizeLag9"

global noPrizeLeadLag "noPrizeLead9 noPrizeLead8 noPrizeLead7 noPrizeLead6 noPrizeLead5 noPrizeLead4 noPrizeLead3 noPrizeLead2 noPrizeLead0 noPrizeLag1 noPrizeLag2 noPrizeLag3 noPrizeLag4 noPrizeLag5 noPrizeLag6 noPrizeLag7 noPrizeLag8 noPrizeLag9"

global periodFE "period1 period2 period3 period4 period5 period6 period7 period8 period9 period10"

/*------------------------------------------------------------------------------
  3.3: Variable Labels
------------------------------------------------------------------------------*/

// Label all variables for tables
label var Subject "Subject number within session"
label var assets "Assets (tokens)"
label var save "Standard Savings"
label var invest "PLSA Savings"
label var consume "Tokens Consumed"
label var optimalConsume "Optimal Consumption"
label var consumptionError "Dev. from Optimal Cons."
label var absMpcError "Abs. MPC Error"
label var incurexpense "Expense Incurred"
label var female "Female"
label var high_income "Income \$>\\$20k\$"
label var high_GPA "GPA \$>3.0\$"
label var upperclassman "Upperclassman"
label var anyPls "Any PLSA"
label var lowPrize "Low Prize PLSA"
label var highPrize "High Prize PLSA"
label var optimalMpc "Optimal MPC"
label var mpcError "MPC Error"
label var TotalProfit "Total Earnings"
label var win "Win PLSA Prize"
label var income "Income"
label var rate "Interest Rate"
label var R "CARA Risk Aversion Parameter"
label var probexp "Probability of Shock"
label var expense "Shock Amount"
label var Treatment "Treatment Number"
label var observedMpc "Observed MPC"
label var maxconvert "Max Conversion"
label var prize "PLSA Prize Size"
label var originalPeriod "Original Period Number"
label var Period "Period (1-10)"
label var second "Second Game"
label var optimalEarnings "Optimal Earnings"
label var totalEarn "Total Earnings"
label var SessionNumber "Session Number"
label var welfareLoss "Welfare Loss"

/*==============================================================================
  SECTION 4: MAIN ANALYSIS
==============================================================================*/

/*------------------------------------------------------------------------------
  4.1: Summary Statistics
------------------------------------------------------------------------------*/

estpost sum assets save invest consume incurexpense highPrize lowPrize anyPls ///
            second female high_GPA high_income upperclassman

esttab using "$root/tables/TableSummaryStats.tex", ///
    cells("mean(fmt(2)) sd(fmt(2)) min(fmt(0)) max(fmt(0))") ///
    replace label ///
    collabels("Mean" "St. Dev." "Min." "Max") ///
    style(tex) booktabs wide nonum

estimates clear

/*------------------------------------------------------------------------------
  4.2: Treatment Effects on Behavioral Optimality
------------------------------------------------------------------------------*/

// Regression: Absolute MPC Error (primary outcome)
eststo absMpcError1: reghdfe absMpcError anyPls $controls, vce(cluster UniqueID)
eststo absMpcError2: reghdfe absMpcError anyPls second $controls, vce(cluster UniqueID)
eststo absMpcError3: reghdfe absMpcError highPrize lowPrize $controls, vce(cluster UniqueID)
eststo absMpcError4: reghdfe absMpcError highPrize lowPrize second $controls, vce(cluster UniqueID)

esttab absMpcError1 absMpcError2 absMpcError3 absMpcError4 ///
    using "$root/tables/TableAbsMpcError.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

/*------------------------------------------------------------------------------
  4.3: Treatment Effects on Bank Account Balances
------------------------------------------------------------------------------*/

eststo save1: reghdfe save anyPls $controls, vce(cluster UniqueID)
eststo save2: reghdfe save anyPls second $controls, vce(cluster UniqueID)
eststo save3: reghdfe save highPrize lowPrize $controls, vce(cluster UniqueID)
eststo save4: reghdfe save highPrize lowPrize second $controls, vce(cluster UniqueID)

esttab save1 save2 save3 save4 ///
    using "$root/tables/TableBankAccountEffect.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

/*------------------------------------------------------------------------------
  4.4: Treatment Effects on Total Earnings
------------------------------------------------------------------------------*/

eststo earnings1: reghdfe totalEarn anyPls $controls, vce(cluster UniqueID)
eststo earnings2: reghdfe totalEarn anyPls second $controls, vce(cluster UniqueID)
eststo earnings3: reghdfe totalEarn highPrize lowPrize $controls, vce(cluster UniqueID)
eststo earnings4: reghdfe totalEarn highPrize lowPrize second $controls, vce(cluster UniqueID)

esttab earnings1 earnings2 earnings3 earnings4 ///
    using "$root/tables/TableEarningsEffect.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

/*------------------------------------------------------------------------------
  4.5: Heterogeneity by Risk Aversion
------------------------------------------------------------------------------*/

// Bank account balances by risk aversion
eststo allRisk: reghdfe save highPrize lowPrize second $controls, vce(cluster UniqueID)
eststo riskAverse: reghdfe save highPrize lowPrize second $controls if broadly_risk_averse == 1, vce(cluster UniqueID)
eststo notRiskAverse: reghdfe save highPrize lowPrize second $controls if broadly_not_risk_averse == 1, vce(cluster UniqueID)

esttab allRisk riskAverse notRiskAverse ///
    using "$root/tables/TableBankAccountEffectRisk.tex", ///
    replace label ///
    cells(b(star fmt(2)) se(par fmt(2)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) ///
    mlabels("Full Sample" "Risk Averse" "Not Risk Averse") ///
    nonum varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(second highPrize lowPrize _cons)

estimates clear

// Total savings by risk aversion
eststo allRisk: reghdfe totalSave highPrize lowPrize second $controls, vce(cluster UniqueID)
eststo riskAverse: reghdfe totalSave highPrize lowPrize second $controls if broadly_risk_averse == 1, vce(cluster UniqueID)
eststo notRiskAverse: reghdfe totalSave highPrize lowPrize second $controls if broadly_not_risk_averse == 1, vce(cluster UniqueID)

esttab allRisk riskAverse notRiskAverse ///
    using "$root/tables/TableTotalSavingsEffectRisk.tex", ///
    replace label ///
    cells(b(star fmt(2)) se(par fmt(2)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) ///
    mlabels("Full Sample" "Risk Averse" "Not Risk Averse") ///
    nonum varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(second highPrize lowPrize _cons)

estimates clear

// Earnings by risk aversion
eststo allRisk: reghdfe totalEarn highPrize lowPrize second $controls, vce(cluster UniqueID)
eststo riskAverse: reghdfe totalEarn highPrize lowPrize second $controls if broadly_risk_averse == 1, vce(cluster UniqueID)
eststo notRiskAverse: reghdfe totalEarn highPrize lowPrize second $controls if broadly_not_risk_averse == 1, vce(cluster UniqueID)

esttab allRisk riskAverse notRiskAverse ///
    using "$root/tables/TableEarningsEffectRisk.tex", ///
    replace label ///
    cells(b(star fmt(3)) se(par fmt(3)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) ///
    mlabels("Full Sample" "Risk Averse" "Not Risk Averse") ///
    nonum varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(second highPrize lowPrize _cons)

estimates clear

// Absolute MPC error by risk aversion
eststo allRisk: reghdfe absMpcError highPrize lowPrize second $controls, vce(cluster UniqueID)
eststo riskAverse: reghdfe absMpcError highPrize lowPrize second $controls if broadly_risk_averse == 1, vce(cluster UniqueID)
eststo notRiskAverse: reghdfe absMpcError highPrize lowPrize second $controls if broadly_not_risk_averse == 1, vce(cluster UniqueID)

esttab allRisk riskAverse notRiskAverse ///
    using "$root/tables/TableAbsMpcErrorEffectRisk.tex", ///
    replace label ///
    cells(b(star fmt(3)) se(par fmt(3)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) ///
    mlabels("Full Sample" "Risk Averse" "Not Risk Averse") ///
    nonum varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(second highPrize lowPrize _cons)

estimates clear

// Borrowing probability by risk aversion
eststo allRisk: reghdfe borrow highPrize lowPrize second $controls if incurexpense == 1, vce(cluster UniqueID)
eststo riskAverse: reghdfe borrow highPrize lowPrize second $controls if (broadly_risk_averse == 1) & (incurexpense == 1), vce(cluster UniqueID)
eststo notRiskAverse: reghdfe borrow highPrize lowPrize second $controls if (broadly_not_risk_averse == 1) & (incurexpense == 1), vce(cluster UniqueID)

esttab allRisk riskAverse notRiskAverse ///
    using "$root/tables/TableBorrowEffectRisk.tex", ///
    replace label ///
    cells(b(star fmt(2)) se(par fmt(2)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) ///
    mlabels("Full Sample" "Risk Averse" "Not Risk Averse") ///
    nonum varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(second highPrize lowPrize _cons)

estimates clear

/*------------------------------------------------------------------------------
  4.6: Figures - Bar Graphs by Risk Aversion
------------------------------------------------------------------------------*/

// Bank account balances by risk aversion and treatment
graph hbar (meanci) save, ///
    over(prizeLevel) ///
    over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
    ytitle("Total Tokens Saved in Bank Account", size(large)) ///
    ciline(lcolor(black) lwidth(.5)) ///
    ylabel(0(10)95) ///
    asyvars ///
    bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
    bargap(10) ///
    intensity(*0.75) ///
    text(2 91 "Bank Account Only", place(e) justification(left) size(medium)) ///
    text(2 76 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
    text(2 61.5 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
    text(2 39 "Bank Account Only", place(e) justification(left) size(medium)) ///
    text(2 24.5 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
    text(2 10 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
    legend(off) ///
    blabel(bar, format(%9.1f) place(ne)) ///
    title("Bank Account Balances Decline with PLSA Access") ///
    name(bankAccountByRiskBarGraph, replace)

graph export "$root/figures/bankAccountByRiskBarGraph.pdf", as(pdf) replace

// Total savings by risk aversion and treatment
graph hbar (meanci) totalSave, ///
    over(prizeLevel) ///
    over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
    ytitle("Total Tokens Saved (Bank Account + PLSA)", size(large)) ///
    ciline(lcolor(black) lwidth(.5)) ///
    ylabel(0(10)95) ///
    asyvars ///
    bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
    bargap(10) ///
    intensity(*0.75) ///
    text(2 91 "Bank Account Only", place(e) justification(left) size(medium)) ///
    text(2 76 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
    text(2 61.5 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
    text(2 39 "Bank Account Only", place(e) justification(left) size(medium)) ///
    text(2 24.5 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
    text(2 10 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
    legend(off) ///
    blabel(bar, format(%9.1f) place(ne)) ///
    title("Total Savings Increase with PLSA Access") ///
    name(totalSaveByRiskBarGraph, replace)

graph export "$root/figures/totalSaveByRiskBarGraph.pdf", as(pdf) replace

// Total earnings by risk aversion and treatment
graph hbar (meanci) totalEarn, ///
    over(prizeLevel) ///
    over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
    ytitle("Total Earnings (\$)", size(large)) ///
    ciline(lcolor(black) lwidth(.5)) ///
    ylabel(0(.5)5) ///
    asyvars ///
    bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
    bargap(10) ///
    intensity(*0.75) ///
    text(.1 91 "Bank Account Only", place(e) justification(left) size(medium)) ///
    text(.1 76 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
    text(.1 61.5 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
    text(.1 39 "Bank Account Only", place(e) justification(left) size(medium)) ///
    text(.1 24.5 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
    text(.1 10 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
    legend(off) ///
    blabel(bar, format(%9.2f) place(ne)) ///
    title("Earnings Comparable Across Treatments") ///
    name(totalEarnByRiskBarGraph, replace)

graph export "$root/figures/totalEarnByRiskBarGraph.pdf", as(pdf) replace

// PLSA savings by risk aversion and treatment
graph hbar (meanci) invest if anyPls == 1, ///
    over(prizeLevel) ///
    over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
    ytitle("Tokens Saved in PLSA", size(large)) ///
    ciline(lcolor(black) lwidth(.5)) ///
    ylabel(0(10)40) ///
    asyvars ///
    bar(2, color(green)) bar(3, color(midblue)) ///
    bargap(10) ///
    intensity(*0.75) ///
    text(.5 76 "Low PLSA", place(e) justification(left) size(medium)) ///
    text(.5 61.5 "High PLSA", place(e) justification(left) size(medium)) ///
    text(.5 24.5 "Low PLSA", place(e) justification(left) size(medium)) ///
    text(.5 10 "High PLSA", place(e) justification(left) size(medium)) ///
    legend(off) ///
    blabel(bar, format(%9.1f) place(ne)) ///
    title("PLSA Savings Increase with Prize Size") ///
    name(plsaSaveByRiskBarGraph, replace)

graph export "$root/figures/plsaSaveByRiskBarGraph.pdf", as(pdf) replace

/*------------------------------------------------------------------------------
  4.7: Figures - Descriptive Statistics
------------------------------------------------------------------------------*/

// Frequency of expense occurrence by period
graph bar (count) incurexpense if incurexpense == 1, ///
    over(Period) ///
    ytitle("Number of Shocks", size(large)) ///
    ylabel(0(20)120) ///
    bar(1, color(navy)) ///
    blabel(bar, format(%9.0f) place(outside)) ///
    title("Financial Shocks Distributed Across Periods") ///
    name(expenseFrequency, replace)

graph export "$root/figures/expenseFrequency.pdf", as(pdf) replace

/*------------------------------------------------------------------------------
  4.8: Event Study - Assets
------------------------------------------------------------------------------*/

// Event study: Asset levels around financial shocks
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    second $controls $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyAssets, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-200(50)50, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Assets (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyAssets, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/eventStudyAssets.pdf", as(pdf) replace

/*------------------------------------------------------------------------------
  4.9: Event Study - Deviations from Optimality
------------------------------------------------------------------------------*/

// Event study: Consumption deviations around financial shocks
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    second $controls $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyOptimality, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-100(25)100, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Deviation from Optimality (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyOptimality, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/eventStudyOptimality.pdf", as(pdf) replace

/*==============================================================================
  SECTION 5: ROBUSTNESS CHECKS (APPENDIX)
==============================================================================*/

/*------------------------------------------------------------------------------
  5.1: Robustness Check - No Control Variables
------------------------------------------------------------------------------*/

// Absolute MPC error without controls
eststo absMpcError1: reghdfe absMpcError anyPls, vce(cluster UniqueID)
eststo absMpcError2: reghdfe absMpcError anyPls second, vce(cluster UniqueID)
eststo absMpcError3: reghdfe absMpcError highPrize lowPrize, vce(cluster UniqueID)
eststo absMpcError4: reghdfe absMpcError highPrize lowPrize second, vce(cluster UniqueID)

esttab absMpcError1 absMpcError2 absMpcError3 absMpcError4 ///
    using "$root/tables/AppendixNoControlsTableAbsMpcError.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

// Total earnings without controls
eststo earnings1: reghdfe totalEarn anyPls, vce(cluster UniqueID)
eststo earnings2: reghdfe totalEarn anyPls second, vce(cluster UniqueID)
eststo earnings3: reghdfe totalEarn highPrize lowPrize, vce(cluster UniqueID)
eststo earnings4: reghdfe totalEarn highPrize lowPrize second, vce(cluster UniqueID)

esttab earnings1 earnings2 earnings3 earnings4 ///
    using "$root/tables/AppendixNoControlsTableEarningsEffect.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

// Assets at time of shock without controls
eststo assets1: reg assets anyPls if incurexpense == 1, vce(cluster UniqueID)
eststo assets2: reg assets anyPls second if incurexpense == 1, vce(cluster UniqueID)
eststo assets3: reg assets highPrize lowPrize if incurexpense == 1, vce(cluster UniqueID)
eststo assets4: reg assets highPrize lowPrize second if incurexpense == 1, vce(cluster UniqueID)

esttab assets1 assets2 assets3 assets4 ///
    using "$root/tables/AppendixNoControlsTableAssets.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

// Borrowing probability without controls
eststo borrow1: reg borrow anyPls if incurexpense == 1, vce(cluster UniqueID)
eststo borrow2: reg borrow anyPls second if incurexpense == 1, vce(cluster UniqueID)
eststo borrow3: reg borrow highPrize lowPrize if incurexpense == 1, vce(cluster UniqueID)
eststo borrow4: reg borrow highPrize lowPrize second if incurexpense == 1, vce(cluster UniqueID)

esttab borrow1 borrow2 borrow3 borrow4 ///
    using "$root/tables/AppendixNoControlsTableBorrow.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls second highPrize lowPrize _cons)

estimates clear

// Event study: Assets without controls
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    second $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyAssets, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-200(50)50, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Assets (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyAssets, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/AppendixNoControlseventStudyAssets.pdf", as(pdf) replace

// Event study: Optimality without controls
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    second $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyOptimality, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-100(25)100, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Deviation from Optimality (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyOptimality, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/AppendixNoControlseventStudyOptimality.pdf", as(pdf) replace

/*------------------------------------------------------------------------------
  5.2: Robustness Check - First Sequence Only
------------------------------------------------------------------------------*/

preserve
drop if second == 1

// Absolute MPC error - first sequence only
eststo absMpcError1: reghdfe absMpcError anyPls $controls, vce(cluster UniqueID)
eststo absMpcError3: reghdfe absMpcError highPrize lowPrize $controls, vce(cluster UniqueID)

esttab absMpcError1 absMpcError3 ///
    using "$root/tables/AppendixFirstSequenceOnlyTableAbsMpcError.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Total earnings - first sequence only
eststo earnings1: reghdfe totalEarn anyPls $controls, vce(cluster UniqueID)
eststo earnings3: reghdfe totalEarn highPrize lowPrize $controls, vce(cluster UniqueID)

esttab earnings1 earnings3 ///
    using "$root/tables/AppendixFirstSequenceOnlyTableEarningsEffect.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Assets at time of shock - first sequence only
eststo assets1: reg assets anyPls $controls if incurexpense == 1, vce(cluster UniqueID)
eststo assets3: reg assets highPrize lowPrize $controls if incurexpense == 1, vce(cluster UniqueID)

esttab assets1 assets3 ///
    using "$root/tables/AppendixFirstSequenceOnlyTableAssets.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Borrowing probability - first sequence only
eststo borrow1: reg borrow anyPls $controls if incurexpense == 1, vce(cluster UniqueID)
eststo borrow3: reg borrow highPrize lowPrize $controls if incurexpense == 1, vce(cluster UniqueID)

esttab borrow1 borrow3 ///
    using "$root/tables/AppendixFirstSequenceOnlyTableBorrow.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Event study: Assets - first sequence only
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    $controls $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyAssets, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-200(50)50, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Assets (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyAssets, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/AppendixFirstSequenceOnlyeventStudyAssets.pdf", as(pdf) replace

// Event study: Optimality - first sequence only
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    $controls $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyOptimality, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-100(25)100, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Deviation from Optimality (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyOptimality, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/AppendixFirstSequenceOnlyeventStudyOptimality.pdf", as(pdf) replace

restore

/*------------------------------------------------------------------------------
  5.3: Robustness Check - Second Sequence Only
------------------------------------------------------------------------------*/

preserve
drop if second == 0

// Absolute MPC error - second sequence only
eststo absMpcError1: reghdfe absMpcError anyPls $controls, vce(cluster UniqueID)
eststo absMpcError3: reghdfe absMpcError highPrize lowPrize $controls, vce(cluster UniqueID)

esttab absMpcError1 absMpcError3 ///
    using "$root/tables/AppendixSecondSequenceOnlyTableAbsMpcError.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Total earnings - second sequence only
eststo earnings1: reghdfe totalEarn anyPls $controls, vce(cluster UniqueID)
eststo earnings3: reghdfe totalEarn highPrize lowPrize $controls, vce(cluster UniqueID)

esttab earnings1 earnings3 ///
    using "$root/tables/AppendixSecondSequenceOnlyTableEarningsEffect.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Assets at time of shock - second sequence only
eststo assets1: reg assets anyPls $controls if incurexpense == 1, vce(cluster UniqueID)
eststo assets3: reg assets highPrize lowPrize $controls if incurexpense == 1, vce(cluster UniqueID)

esttab assets1 assets3 ///
    using "$root/tables/AppendixSecondSequenceOnlyTableAssets.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Borrowing probability - second sequence only
eststo borrow1: reg borrow anyPls $controls if incurexpense == 1, vce(cluster UniqueID)
eststo borrow3: reg borrow highPrize lowPrize $controls if incurexpense == 1, vce(cluster UniqueID)

esttab borrow1 borrow3 ///
    using "$root/tables/AppendixSecondSequenceOnlyTableBorrow.tex", ///
    replace label ///
    cells(b(star fmt(4)) se(par fmt(4)) N) ///
    stats(N, fmt(0)) ///
    collabels(,none) mlabels(,none) ///
    varwidth(16) modelwidth(10) ///
    style(tex) starl(* 0.10 ** 0.05 *** 0.01) ///
    booktabs wide ///
    keep(anyPls highPrize lowPrize _cons)

estimates clear

// Event study: Assets - second sequence only
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    $controls $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyAssets, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-200(50)50, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Assets (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyAssets, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/AppendixSecondSequenceOnlyeventStudyAssets.pdf", as(pdf) replace

// Event study: Optimality - second sequence only
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag ///
    $controls $periodFE, vce(cluster UniqueID)

coefplot ///
    (eventStudyOptimality, keep(highPrize*) ///
        label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*) ///
        label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*) ///
        label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)) ///
    , ///
    relocate( ///
        highPrizeLead9=-9 highPrizeLead8=-8 highPrizeLead7=-7 highPrizeLead6=-6 highPrizeLead5=-5 ///
        highPrizeLead4=-4 highPrizeLead3=-3 highPrizeLead2=-2 highPrizeLead0=0 ///
        highPrizeLag1=1 highPrizeLag2=2 highPrizeLag3=3 highPrizeLag4=4 highPrizeLag5=5 ///
        highPrizeLag6=6 highPrizeLag7=7 highPrizeLag8=8 highPrizeLag9=9 ///
        lowPrizeLead9=-9 lowPrizeLead8=-8 lowPrizeLead7=-7 lowPrizeLead6=-6 lowPrizeLead5=-5 ///
        lowPrizeLead4=-4 lowPrizeLead3=-3 lowPrizeLead2=-2 lowPrizeLead0=0 ///
        lowPrizeLag1=1 lowPrizeLag2=2 lowPrizeLag3=3 lowPrizeLag4=4 lowPrizeLag5=5 ///
        lowPrizeLag6=6 lowPrizeLag7=7 lowPrizeLag8=8 lowPrizeLag9=9 ///
        noPrizeLead9=-9 noPrizeLead8=-8 noPrizeLead7=-7 noPrizeLead6=-6 noPrizeLead5=-5 ///
        noPrizeLead4=-4 noPrizeLead3=-3 noPrizeLead2=-2 noPrizeLead0=0 ///
        noPrizeLag1=1 noPrizeLag2=2 noPrizeLag3=3 noPrizeLag4=4 noPrizeLag5=5 ///
        noPrizeLag6=6 noPrizeLag7=7 noPrizeLag8=8 noPrizeLag9=9 ///
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-100(25)100, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Deviation from Optimality (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
    name(eventStudyOptimality, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), ///
         norescaling ///
         legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0))

graph export "$root/figures/AppendixSecondSequenceOnlyeventStudyOptimality.pdf", as(pdf) replace

restore

/*==============================================================================
  SAVE FINAL DATASET
==============================================================================*/

save "$root/code/stata/data/subjects.dta", replace

/*==============================================================================
  END OF ANALYSIS
==============================================================================*/
