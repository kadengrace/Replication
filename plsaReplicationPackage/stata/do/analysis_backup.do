/*==============================================================================
  PRIZE-LINKED SAVINGS AND FINANCIAL SHOCKS: COMPLETE ANALYSIS PIPELINE
  
  Author: Kaden Grace, University of Tennessee Knoxville
  Date: September 2025
  
  OVERVIEW:
  This file performs the complete statistical analysis for the PLSA experiment.
  The analysis pipeline processes experimental data through several stages:
  
  1. Data Import: Imports optimized theoretical benchmarks from MATLAB
  2. Data Cleaning: Merges experimental and questionnaire data
  3. Variable Generation: Creates treatment indicators and outcome measures
  4. Event Study Setup: Constructs lead/lag variables around financial shocks
  5. Statistical Analysis: Runs regressions and generates all paper outputs
  
  DATA SOURCES:
  - Primary: clean_data.csv (from MATLAB life-cycle optimization)
  - Secondary: Questionnaire Excel files (demographics and risk preferences)
  
  OUTPUTS GENERATED:
  - Figures: 30+ PDF files showing treatment effects and dynamics
  - Tables: 25+ LaTeX tables for paper inclusion
  - Summary Statistics: Descriptive statistics and sample composition
  
  EXECUTION NOTES:
  - Requires reghdfe package for high-dimensional fixed effects
  - Uses forward slashes for cross-platform compatibility
  - All file paths constructed relative to root directory
  - Estimated runtime: 5-10 minutes depending on system
==============================================================================*/

// STATA ENVIRONMENT SETUP
clear all
set more off                    // Disable "more" prompts for batch execution
*set scheme s1color             // Use publication-quality graph scheme
graph set window fontface "Times New Roman"

// ROOT DIRECTORY CONFIGURATION
// Use forward slashes for cross-platform compatibility
global root "C:/Users/Kaden/Desktop/Research/plsa"

*log using "$root/code/stata/log/analysis.txt"
// IMPORT EXPERIMENTAL DATA
// Import the cleaned data from MATLAB optimization containing theoretical benchmarks
import delimited using "$root/code/matlab/output/clean_data.csv", case(preserve) clear

/*==============================================================================
  SECTION 1: DATA CLEANING AND PREPARATION
==============================================================================*/

/*------------------------------------------------------------------------------
  SUBSECTION 1.1: Session Management and Data Structure
------------------------------------------------------------------------------*/

// EXPERIMENTAL SESSION MAPPING
// The experiment was conducted across 11 sessions over 6 months
// Each session had different numbers of participants due to show-up rates
// SessionID format: YYMMDD_HHMM (year-month-day_hour-minute)

gen SessionNumber = .
replace SessionNumber = 1 if SessionID == "240424_1220"  // April 24, 2024 - 24 participants
replace SessionNumber = 2 if SessionID == "240503_0958"  // May 3, 2024 AM - 24 participants  
replace SessionNumber = 3 if SessionID == "240503_1240"  // May 3, 2024 PM - 19 participants
replace SessionNumber = 4 if SessionID == "240503_1441"  // May 3, 2024 Eve - 6 participants
replace SessionNumber = 5 if SessionID == "240508_1011"  // May 8, 2024 - 17 participants
replace SessionNumber = 6 if SessionID == "240918_1345"  // September 18, 2024 - 15 participants
replace SessionNumber = 7 if SessionID == "240920_0936"  // September 20, 2024 AM - 7 participants
replace SessionNumber = 8 if SessionID == "240920_1047"  // September 20, 2024 PM - 3 participants
replace SessionNumber = 9 if SessionID == "241002_1409"  // October 2, 2024 PM - 16 participants
replace SessionNumber = 10 if SessionID == "241002_1555" // October 2, 2024 Eve - 8 participants
replace SessionNumber = 11 if SessionID == "241004_1013" // October 4, 2024 - Final session




/*------------------------------------------------------------------------------
  SUBSECTION 1.2: Unique Participant ID Construction
------------------------------------------------------------------------------*/

// PROBLEM: Subject numbers restart at 1 within each session
// SOLUTION: Create cumulative unique IDs across all sessions
// METHOD: Add cumulative participant counts from previous sessions
gen UniqueID = Subject

// Apply cumulative offsets based on actual session participation
// These numbers come from actual show-up rates in each session
replace UniqueID = UniqueID + 24 if SessionNumber >= 2   // After session 1 (24 people)
replace UniqueID = UniqueID + 24 if SessionNumber >= 3   // After session 2 (24 people)
replace UniqueID = UniqueID + 19 if SessionNumber >= 4   // After session 3 (19 people)
replace UniqueID = UniqueID + 6 if SessionNumber >= 5    // After session 4 (6 people)
replace UniqueID = UniqueID + 17 if SessionNumber >= 6   // After session 5 (17 people)
replace UniqueID = UniqueID + 15 if SessionNumber >= 7   // After session 6 (15 people)
replace UniqueID = UniqueID + 7 if SessionNumber >= 8    // After session 7 (7 people)
replace UniqueID = UniqueID + 3 if SessionNumber >= 9    // After session 8 (3 people)
replace UniqueID = UniqueID + 16 if SessionNumber >= 10  // After session 9 (16 people)
replace UniqueID = UniqueID + 8 if SessionNumber == 11   // Session 10 offset (8 people)


// PANEL DATA STRUCTURE SETUP
// originalPeriod: actual period number when participant played (1-20)
// Period: standardized period within each 10-period game (1-10)
rename original_Period originalPeriod
xtset UniqueID originalPeriod, delta(1)

/*------------------------------------------------------------------------------
  SUBSECTION 1.3: Questionnaire Data Import and Processing
------------------------------------------------------------------------------*/

// POST-EXPERIMENT QUESTIONNAIRE PROCESSING
// After each experimental session, participants completed a questionnaire with:
// - Demographics (age, gender, income, education)
// - Risk preferences (Holt-Laury lottery choice task)
// - Financial background questions
// This data was collected in separate Excel files that need to be merged
preserve 
clear all

// Define list of questionnaire Excel files (one per session)
// Note: File timestamps may differ from experimental session times
local files "240424_1300_questionnaires 240503_0958_questionnaires 240503_1240_questionnaires 240503_1441_questionnaires 240508_1011_questionnaires 240918_1345_questionnaires 240920_0936_questionnaires 240920_1047_questionnaires 241002_1409_questionnaires 241002_1555_questionnaires 241004_1013_questionnaires"

// STEP 1: Convert Excel files to Stata format for faster processing
foreach file in `files' {
    capture import excel "$root/code/stata/data/questionnaires files/`file'", firstrow clear
    if _rc == 0 {
        save "$root/code/stata/data/questionnaires files/`file'.dta", replace
    }
}

// STEP 2: Combine all questionnaire files into single dataset
use "$root/code/stata/data/questionnaires files/240424_1300_questionnaires.dta", clear

// Remove first session from loop to avoid double-loading
local files "240503_0958_questionnaires 240503_1240_questionnaires 240503_1441_questionnaires 240508_1011_questionnaires 240918_1345_questionnaires 240920_0936_questionnaires 240920_1047_questionnaires 241002_1409_questionnaires 241002_1555_questionnaires 241004_1013_questionnaires"

foreach file in `files' {
    append using "../data/questionnaires files/`file'.dta", force
}

// STEP 3: Clean variable names and fix data inconsistencies
rename income question_income       // Avoid conflict with experimental variable
rename expense question_expense     // Avoid conflict with shock variable
replace SessionID = "240424_1220" if SessionID == "240424_1300"  // Fix timestamp mismatch

// Save consolidated questionnaire dataset
save "$root/code/stata/data/questionnaire.dta", replace

restore

// STEP 4: Merge questionnaire data with experimental data
merge m:1 SessionID Subject using "$root/code/stata/data/questionnaire.dta"

// Drop questionnaire-only observations (participants who didn't complete experiment)
drop if _merge == 2
drop _merge

/*------------------------------------------------------------------------------
  SUBSECTION 1.4: Treatment and Demographic Variable Generation
------------------------------------------------------------------------------*/

// EXPERIMENTAL DESIGN OVERVIEW:
// This is a within-subjects experiment where each participant experiences 
// multiple treatments across different 10-period games within a single session.
// The randomization occurs at the participant-treatment level.

/*--- DEMOGRAPHIC VARIABLES ---*/
// Generate binary demographic indicators from questionnaire responses
gen female = (sex=="Female")              // Gender indicator

/*--- TREATMENT INDICATORS ---*/
// EXPERIMENTAL TREATMENTS:
// The experiment uses a within-subjects design with three treatments:
// Treatment 1: Control (No PLSA) - participants have access only to standard savings
// Treatment 5: High Prize PLSA - PLSA with 6× income prize (120 tokens)  
// Treatment 6: Low Prize PLSA - PLSA with 3× income prize (60 tokens)

// Create treatment indicator variables
gen lowPrize = (Treatment==6)              // Low Prize PLSA treatment indicator
gen highPrize = (Treatment == 5)           // High Prize PLSA treatment indicator  
gen anyPls = (Treatment ==6) | (Treatment==5)  // Any PLSA treatment indicator


/*--- TEMPORAL STRUCTURE VARIABLES ---*/
// WITHIN-SESSION STRUCTURE:
// Each participant plays two 10-period games in a single session
// originalPeriod: ranges 1-20 (actual period sequence)
// Period: standardized 1-10 within each game
// second: indicates whether observation comes from second game

gen second = (originalPeriod > 10)         // Second game indicator

/*------------------------------------------------------------------------------
  SUBSECTION 1.5: Outcome Variable Construction
------------------------------------------------------------------------------*/

// THEORETICAL BENCHMARKS FROM MATLAB OPTIMIZATION:
// The MATLAB code solved the dynamic optimization problem to generate
// theoretical benchmarks for each participant given their experimental conditions.
// These serve as comparison points for measuring behavioral deviations.

/*--- PRIMARY OUTCOME VARIABLES ---*/

// CONSUMPTION BEHAVIOR MEASURES:
rename optimal_consume optimalConsume        // Theoretical optimal consumption (from MATLAB)
gen consumptionError = consume - optimalConsume  // Deviation from optimal consumption

// MARGINAL PROPENSITY TO CONSUME (MPC) MEASURES:
// MPC = percentage of current assets consumed in a period
rename observed_mpc observedMpc              // Actual MPC from experimental data
rename optimal_mpc optimalMpc                // Theoretical optimal MPC (from MATLAB)
gen mpcError = observedMpc - optimalMpc      // Deviation from optimal MPC

// ABSOLUTE DEVIATION MEASURES:
// Absolute errors provide unsigned measures of deviation magnitude
gen absMpcError = abs(mpcError)              // Absolute MPC error (primary outcome)

/*--- PERIOD-LEVEL AGGREGATIONS ---*/
// Create period-level average errors for time-series analysis
egen avg_error = mean(consumptionError), by(Period)

// Create treatment-specific period averages for plotting
gen avgMpcError = .
egen avgMpcError1 = mean(mpcError) if anyPls == 0, by(Period)      // No PLSA
egen avgMpcError2 = mean(mpcError) if lowPrize == 1, by(Period)    // Low Prize PLSA
egen avgMpcError3 = mean(mpcError) if highPrize == 1, by(Period)   // High Prize PLSA

// Assign appropriate average to each observation
replace avgMpcError = avgMpcError1 if anyPls == 0
replace avgMpcError = avgMpcError2 if lowPrize == 1
replace avgMpcError = avgMpcError3 if highPrize == 1

// Clean up temporary variables
drop avgMpcError1 avgMpcError2 avgMpcError3

/*--- WELFARE AND EARNINGS MEASURES ---*/

// TOTAL EARNINGS CALCULATION:
// Participants earned money based on final experimental outcomes
// Need to extract final earnings for each 10-period game

gen totalEarn = .

// Extract final earnings from first game (second==0)
// Exp2Earn contains cumulative earnings at period 10 of first game
bysort UniqueID (Period): replace totalEarn = Exp2Earn if Period == 10 & second == 0
bysort UniqueID: egen totalEarn0 = max(totalEarn) if second == 0
replace totalEarn = totalEarn0 if second == 0
drop totalEarn0

// Extract final earnings from second game (second==1) 
// Exp3Earn contains cumulative earnings at period 10 of second game
bysort UniqueID (Period): replace totalEarn = Exp3Earn if Period == 10 & second == 1
bysort UniqueID: egen totalEarn1 = max(totalEarn) if second == 1
replace totalEarn = totalEarn1 if second == 1
drop totalEarn1

// WELFARE LOSS CALCULATION:
// Primary welfare measure = foregone earnings due to suboptimal behavior
rename optimal_earnings optimalEarnings      // Theoretical maximum earnings
gen welfareLoss = optimalEarnings - totalEarn    // Welfare loss (positive = bad)


* Generate variables for the subject's risk aversion. This is generated by a lottery choice method proposed by Laury & Holt (AER, 2002). The variable risk_aversion reflects the lottery choice (of 10 options) on which the subject first switched from the risky choice to the safe choice. The location of this switch allows me to estimate the subject's risk aversion parameters under both CARA and CRRA assumptions. 

* Create risk_aversion variable
gen old_risk_aversion = 0 
* Risk variable list
local riskvars "Risk11 Risk12 Risk13 Risk14 Risk15 Risk16 Risk17 Risk18 Risk19 Risk110" 
forvalues subject = 1/157 {  // Loop over subject IDs
     * Create a control variable to stop counting when 0 is found
	 gen byte continue_count = 1 if UniqueID == `subject' 
    foreach riskvar in `riskvars' {
        replace old_risk_aversion = old_risk_aversion + 1 if UniqueID == `subject' & `riskvar' == 1 & continue_count == 1
		* Stop counting once 0 is encountered
        replace continue_count = 0 if UniqueID == `subject' & `riskvar' == 0  
    }
	drop continue_count
}



sum old_risk_aversion



gen risk_aversion = Risk11 + Risk12 + Risk13 + Risk14 + Risk15 + Risk16 + Risk17 + Risk18 + Risk19 + Risk110

sum risk_aversion 

gen old_risk_seeking = (old_risk_aversion < 4) 
gen old_risk_neutral = (old_risk_aversion == 4) 
gen old_risk_averse = (old_risk_aversion >= 5) & (old_risk_aversion < 8)
gen old_very_risk_averse = (old_risk_aversion >=8)

tab old_risk_aversion
tab risk_aversion


tab old_risk_seeking
tab old_risk_neutral
tab old_risk_averse 
tab old_very_risk_averse

gen risk_seeking = (risk_aversion < 4) 
gen risk_neutral = (risk_aversion == 4) 
gen risk_averse = (risk_aversion >= 5) & (risk_aversion < 8)
gen very_risk_averse = (risk_aversion >=8)


tab risk_seeking
tab risk_neutral
tab risk_averse 
tab very_risk_averse

gen broadly_risk_averse = risk_averse + very_risk_averse 
gen broadly_not_risk_averse = risk_seeking + risk_neutral 

tab broadly_risk_averse
tab broadly_not_risk_averse


gen riskAversionCategory =.
replace riskAversionCategory = 0 if risk_seeking==1
replace riskAversionCategory = 1 if risk_neutral==1
replace riskAversionCategory = 2 if risk_averse==1
replace riskAversionCategory = 3 if very_risk_averse==1



drop asset_index
// Reorder variables
sort UniqueID originalPeriod
order UniqueID SessionID originalPeriod Subject assets save invest consume optimalConsume consumptionError observedMpc optimalMpc TotalProfit incurexpense win SessionNumber


label var Subject "Subject number within session"
label var assets "number of tokens at beginning of period"
label var save "tokens saved in standard savings"
label var invest "tokens saved in PLS"
label var consume "tokens converted to dollars (levels)"
label var optimalMpc "optimal choice given the subject's assets (%)"
label var mpcError "gap between observed and optimal behavior (%)"
label var TotalProfit "earnings so far"
label var incurexpense "=1 if shocked this period"
label var win "=1 if win PLS this period"
label var income "income this period"
label var rate "interest rate"
label var R "CARA risk aversion parameter"
label var probexp "probability of shock" 
label var expense "amount of shock" 
label var Treatment "Treatment number being run"
label var consumptionError "gap between observed and optimal behavior (levels)"
label var optimalConsume "optimal choice given the subject's assets (levels)"
label var observedMpc "tokens converted to dollars (%)"
label var maxconvert "maximum dollars able to be earned per period"
label var prize "size of PLS prize in tokens, =1 if no PLS offered"
label var originalPeriod "period the subject actually played this round in the experiment"
label var Period "Period from 1-10, regardless of played first or second"
label var anyPls "Treated with any form of PLS"
label var absMpcError "absolute value of deviation from optimality (%)" 
label var second "Second"
label var optimalEarnings "Dollars subject would have earned if they behave optimally, conditional on facing the same structure of shocks"
label var totalEarn "Dollars subject earned in this set of 10 periods"
label var SessionNumber "Chronological ordering of sessions"
label var lowPrize "=1 if subject offered prize of 60 tokens"
label var highPrize "=1 if subject offered prize of 120 tokens"
label var welfareLoss "Main outcome variable, loss of welfare as a result of suboptimal behavior"


*global controls "female i.question_income i.student i.GPA"
tab question_income, gen(question_income)
gen high_income = (question_income3==1) | (question_income4==1) | (question_income5==1) |(question_income7==1) 
tab student, gen(student)
gen upperclassman = (student2==1) | (student3==1) | (student4==1)
tab GPA, gen(gpa)
gen high_GPA = (gpa3==1) | (gpa4==1) 
global controls "female high_income upperclassman"

label var high_income "Income \$>\\$20k\$"
label var high_GPA "GPA \$>3.0\$"
label var upperclassman "Upperclassman"

label var anyPls "Any PLSA"
label var lowPrize "Low Prize PLSA"
label var highPrize "High Prize PLSA"



* Prepare data for event study estimation
xtset UniqueID originalPeriod
gen shockedThisPeriod = L.incurexpense
replace shockedThisPeriod =0 if shockedThisPeriod ==.
replace incurexpense = shockedThisPeriod
drop shockedThisPeriod
gen borrow = (incurexpense == 1 & assets < 0)
gen periodShocked = Period if incurexpense == 1
bysort UniqueID Treatment: egen first_shock = min(periodShocked)
gen firstPeriodShocked = first_shock if !missing(first_shock)
drop first_shock
sort UniqueID Treatment Period
bysort UniqueID Treatment: gen already_shocked = (Period >= firstPeriodShocked)
bysort UniqueID Treatment: gen periods_since_shock = Period - firstPeriodShocked
gen prizeLevel =.
replace prizeLevel = 0 if anyPls == 0
replace prizeLevel = 1 if lowPrize == 1
replace prizeLevel = 2 if highPrize == 1



tab periods_since_shock, gen(leadlag)

gen noPrize = (prizeLevel == 0)

* Generate highPrize interaction variables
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

* Generate lowPrize interaction variables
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

* Generate noPrize interaction variables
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

tab Period, gen(period)


global highPrizeLeadLag "highPrizeLead9 highPrizeLead8 highPrizeLead7 highPrizeLead6 highPrizeLead5 highPrizeLead4 highPrizeLead3 highPrizeLead2 highPrizeLead0 highPrizeLag1 highPrizeLag2 highPrizeLag3 highPrizeLag4 highPrizeLag5 highPrizeLag6 highPrizeLag7 highPrizeLag8 highPrizeLag9"


global lowPrizeLeadLag "lowPrizeLead9 lowPrizeLead8 lowPrizeLead7 lowPrizeLead6 lowPrizeLead5 lowPrizeLead4 lowPrizeLead3 lowPrizeLead2 lowPrizeLead0 lowPrizeLag1 lowPrizeLag2 lowPrizeLag3 lowPrizeLag4 lowPrizeLag5 lowPrizeLag6 lowPrizeLag7 lowPrizeLag8 lowPrizeLag9"

* omits noPrizeLead1 for use as constant
global noPrizeLeadLag "noPrizeLead9 noPrizeLead8 noPrizeLead7 noPrizeLead6 noPrizeLead5 noPrizeLead4 noPrizeLead3 noPrizeLead2 noPrizeLead0 noPrizeLag1 noPrizeLag2 noPrizeLag3 noPrizeLag4 noPrizeLag5 noPrizeLag6 noPrizeLag7 noPrizeLag8 noPrizeLag9"

global periodFE "period1 period2 period3 period4 period5 period6 period7 period8 period9 period10"



* Generate interactions between treatment variables and period indicators 
forvalues i = 1/10 {
    gen highPrizePeriod`i' = highPrize * period`i'
    gen lowPrizePeriod`i' = lowPrize * period`i'
    gen noPrizePeriod`i' = noPrize * period`i'
}

* Create macros to hold all the period interaction variables
global highPrizePeriod "highPrizePeriod1 highPrizePeriod2 highPrizePeriod3 highPrizePeriod4 highPrizePeriod5 highPrizePeriod6 highPrizePeriod7 highPrizePeriod8 highPrizePeriod9 highPrizePeriod10"
global lowPrizePeriod "lowPrizePeriod1 lowPrizePeriod2 lowPrizePeriod3 lowPrizePeriod4 lowPrizePeriod5 lowPrizePeriod6 lowPrizePeriod7 lowPrizePeriod8 lowPrizePeriod9 lowPrizePeriod10"
global noPrizePeriod "noPrizePeriod1 noPrizePeriod2 noPrizePeriod3 noPrizePeriod4 noPrizePeriod5 noPrizePeriod6 noPrizePeriod7 noPrizePeriod8 noPrizePeriod9 noPrizePeriod10"







/*==============================================================================
  SECTION 2: STATISTICAL ANALYSIS
==============================================================================*/

/*==============================================================================
  SUBSECTION 2.1: Regression Tables
==============================================================================*/

// Treatment effects on absolute MPC error
// This measures how close participants come to optimal consumption behavior

eststo absMpcError1: reghdfe absMpcError anyPls $controls , vce(cluster UniqueID)

eststo absMpcError2:  reghdfe absMpcError anyPls second  $controls , vce(cluster UniqueID)

eststo absMpcError3: reghdfe absMpcError highPrize lowPrize $controls , vce(cluster UniqueID)

eststo absMpcError4: reghdfe absMpcError highPrize lowPrize second $controls , vce(cluster UniqueID)

esttab absMpcError1 absMpcError2 absMpcError3 absMpcError4 using "$root\tables\TableAbsMpcError.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)



  

  
  

*** TABLE: Outcome: Assets (tokens) at time of shock
*To what extent has access to a PLSA generated additional savings at the time of a shock?
eststo assets1: reg assets anyPls  $controls  if incurexpense == 1, vce(cluster UniqueID)
eststo assets2: reg assets anyPls second $controls  if incurexpense == 1, vce(cluster UniqueID)

eststo assets3: reg assets highPrize lowPrize  $controls  if incurexpense == 1, vce(cluster UniqueID)

eststo assets4: reg assets highPrize lowPrize second $controls  if incurexpense == 1, vce(cluster UniqueID)


esttab assets1 assets2 assets3 assets4 using "$root\tables\TableAssets.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)

estimates clear 

*** TABLE: Outcome: Probability of borrowing when shocked
* What is the effect of PLSA on the probability that someone had to borrow when hit with a shock?
eststo borrow1: reg borrow anyPls $controls if incurexpense==1, vce(cluster UniqueID)

eststo borrow2: reg borrow anyPls second $controls if incurexpense==1, vce(cluster UniqueID)

eststo borrow3: reg borrow highPrize lowPrize $controls if incurexpense==1, vce(cluster UniqueID)

eststo borrow4: reg borrow highPrize lowPrize second $controls  if incurexpense==1, vce(cluster UniqueID)

esttab borrow1 borrow2 borrow3 borrow4 using "$root\tables\TableBorrow.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)



estimates clear 

*** TABLE: Summary Statistics
estpost sum assets save invest consume incurexpense highPrize lowPrize anyPls second female high_GPA high_income upperclassman
 
label var assets "Assets"
label var save "Standard Savings"
label var invest "PLSA Savings"
label var consume "Tokens Consumed"
label var optimalConsume "Optimal Consumption"
label var consumptionError "Dev. from Optimal Cons."
label var absMpcError "Abs. MPC Error"
label var incurexpense "Expense Incurred"
label var female "Female"

esttab using "$root\tables\TableSummaryStats.tex", cells("mean(fmt(2)) sd(fmt(2)) min(fmt(0)) max(fmt(0))") replace label  collabels("Mean" "St. Dev." "Min." "Max") style(tex) booktabs wide nonum
estimates clear 









***** TABLE RESULTS SPLIT BY RISK AVERSION CATEGORY *********************


*** Outcome: Amount saved in traditional savings account by Risk ***********
eststo allRisk: reghdfe save highPrize lowPrize second $controls ,  vce(cluster UniqueID) 

eststo riskAverse : reghdfe save highPrize lowPrize second  $controls if broadly_risk_averse==1,  vce(cluster UniqueID)

eststo notRiskAverse : reghdfe save highPrize lowPrize second $controls  if broadly_not_risk_averse==1,  vce(cluster UniqueID)

esttab allRisk  riskAverse notRiskAverse using "$root\tables\TableBankAccountEffectRisk.tex", replace label cells(b(star fmt(2)) se(par fmt(2)) N) stats(N, fmt(0)) collabels(,none)  mlabels("Full Sample" "Risk Averse" "Not Risk Averse" ) nonum  varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep( second highPrize lowPrize _cons)

estimates clear


**** Outcome: Total amount saved between traditional and PL savings accounts by Risk********
eststo allRisk: reghdfe totalSave highPrize lowPrize second $controls,  vce(cluster UniqueID) 

eststo riskAverse : reghdfe totalSave highPrize lowPrize second   $controls if broadly_risk_averse==1,  vce(cluster UniqueID)

eststo notRiskAverse : reghdfe totalSave highPrize lowPrize second  $controls if broadly_not_risk_averse==1,  vce(cluster UniqueID)

esttab allRisk  riskAverse notRiskAverse using "$root\tables\TableTotalSavingsEffectRisk.tex", replace label cells(b(star fmt(2)) se(par fmt(2)) N) stats(N, fmt(0)) collabels(,none)  mlabels("Full Sample" "Risk Averse" "Not Risk Averse" ) nonum  varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep( second highPrize lowPrize _cons)



estimates clear

**** Outcome: Earnings by Risk ********
eststo allRisk: reghdfe totalEarn highPrize lowPrize second $controls,  vce(cluster UniqueID) 

eststo riskAverse : reghdfe totalEarn highPrize lowPrize second $controls  if broadly_risk_averse==1,  vce(cluster UniqueID)

eststo notRiskAverse : reghdfe totalEarn highPrize lowPrize second  $controls if broadly_not_risk_averse==1,  vce(cluster UniqueID)

esttab allRisk  riskAverse notRiskAverse using "$root\tables\TableEarningsEffectRisk.tex", replace label cells(b(star fmt(3)) se(par fmt(3)) N) stats(N, fmt(0)) collabels(,none) mlabels("Full Sample" "Risk Averse" "Not Risk Averse" ) nonum varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep( second highPrize lowPrize _cons)


estimates clear 



**** Outcome: Abs. MPC Error by Risk ********
eststo allRisk: reghdfe absMpcError highPrize lowPrize second $controls,  vce(cluster UniqueID) 

eststo riskAverse : reghdfe absMpcError highPrize lowPrize second $controls  if broadly_risk_averse==1,  vce(cluster UniqueID)

eststo notRiskAverse : reghdfe absMpcError highPrize lowPrize second $controls  if broadly_not_risk_averse==1,  vce(cluster UniqueID)

esttab allRisk  riskAverse notRiskAverse using "$root\tables\TableAbsMpcErrorEffectRisk.tex", replace label cells(b(star fmt(3)) se(par fmt(3)) N) stats(N, fmt(0)) collabels(,none) mlabels("Full Sample" "Risk Averse" "Not Risk Averse" ) nonum varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep( second highPrize lowPrize _cons)




*** Outcome: Probability of borrowing when shocked by Risk ***********
eststo allRisk: reghdfe borrow highPrize lowPrize second $controls if incurexpense==1,  vce(cluster UniqueID) 

eststo riskAverse : reghdfe borrow highPrize lowPrize second  $controls if (broadly_risk_averse==1) & (incurexpense==1),  vce(cluster UniqueID)

eststo notRiskAverse : reghdfe borrow highPrize lowPrize second $controls  if (broadly_not_risk_averse==1) & (incurexpense==1),  vce(cluster UniqueID)

esttab allRisk  riskAverse notRiskAverse using "$root\tables\TableBorrowEffectRisk.tex", replace label cells(b(star fmt(2)) se(par fmt(2)) N) stats(N, fmt(0)) collabels(,none)  mlabels("Full Sample" "Risk Averse" "Not Risk Averse" ) nonum  varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep( second highPrize lowPrize _cons)

estimates clear






************************** Figures **************************************************



**** Website figures! (include titles for editorializing and save as .PNG) **********************


*** FIGURE: Bar Graph of Bank Account by Risk Aversion and Prize Type

graph hbar (meanci) save, ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Total Tokens Saved in Bank Account", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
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
	
	
graph export "$root\figures\bankAccountByRiskBarGraph.png", as(png) replace

	


*** FIGURE: Bar Graph of Total Savings by Risk Aversion and Prize Type

graph hbar (meanci) totalSave, ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Total Tokens Saved in Bank Account and PLSA", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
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
	title("Total Savings Unchanged with PLSA Access") /// 
	name(totalSaveByRiskBarGraph, replace)
	
graph export "$root\figures\totalSaveByRiskBarGraph.png", as(png) replace

	

*** FIGURE: Bar Graph of Total Earnings by Risk Aversion and Prize Type

graph hbar (meanci) totalEarn, ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Earnings from Budget Management Task ($)", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
	ylabel(0(.50)4.5) ///
	asyvars /// 
	bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
	bargap(10) ///
	intensity(*0.75) ///
	text(.05 91 "Bank Account Only", place(e) justification(left) size(medium)) ///
	text(.05 76 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
	text(.05 61.5 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
	text(.05 39 "Bank Account Only", place(e) justification(left) size(medium)) ///
	text(.05 24.5 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
	text(.05 10 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
	legend(off) ///
	blabel(bar, format(%9.2f) place(ne)) ///
	title("Earnings Decline with PLSA Access if Risk Averse") /// 
	name(totalEarnByRiskBarGraph, replace)
	
graph export "$root\figures\totalEarnByRiskBarGraph.png", as(png) replace

	
*** FIGURE: Bar Graph of PLSA Savings by Risk Aversion and Prize Type

graph hbar (meanci) invest if (prizeLevel==1 | prizeLevel==2) , ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Total Tokens Saved in PLSA", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
	ylabel(0(10)95) ///
	asyvars /// 
	bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
	bargap(10) ///
	intensity(*0.75) ///
	text(2 86 "Low PLSA", place(e) justification(left) size(medium)) ///
	text(2 66 "High PLSA", place(e) justification(left) size(medium)) ///
	text(2 34 "Low PLSA", place(e) justification(left) size(medium)) ///
	text(2 14 "High PLSA", place(e) justification(left) size(medium)) ///
	legend(off) ///
	blabel(bar, format(%9.1f) place(ne)) ///
	title("PLSA Savings Unaffected by Prize Level") /// 
	name(plsaSaveByRiskBarGraph, replace)
	
graph export "$root\figures\plsaSaveByRiskBarGraph.png", as(png) replace

	



	
**** Paper figures (no titles) 

*** FIGURE: Bar Graph of Bank Account by Risk Aversion and Prize Type

graph hbar (meanci) save, ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Total Tokens Saved in Bank Account", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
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
	name(bankAccountByRiskBarGraph, replace)
	
	
graph export "$root\figures\bankAccountByRiskBarGraph.pdf", as(pdf) replace

	


*** FIGURE: Bar Graph of Total Savings by Risk Aversion and Prize Type

graph hbar (meanci) totalSave, ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Total Tokens Saved in Bank Account and PLSA", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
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
	name(totalSaveByRiskBarGraph, replace)
	
graph export "$root\figures\totalSaveByRiskBarGraph.pdf", as(pdf) replace

	

*** FIGURE: Bar Graph of Total Earnings by Risk Aversion and Prize Type

graph hbar (meanci) totalEarn, ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Earnings from Budget Management Task ($)", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
	ylabel(0(.50)4.5) ///
	asyvars /// 
	bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
	bargap(10) ///
	intensity(*0.75) ///
	text(.05 91 "Bank Account Only", place(e) justification(left) size(medium)) ///
	text(.05 76 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
	text(.05 61.5 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
	text(.05 39 "Bank Account Only", place(e) justification(left) size(medium)) ///
	text(.05 24.5 "Bank Account" "and Low PLSA", place(e) justification(left) size(medium)) ///
	text(.05 10 "Bank Account" "and High PLSA", place(e) justification(left) size(medium)) ///
	legend(off) ///
	blabel(bar, format(%9.2f) place(ne)) ///
	name(totalEarnByRiskBarGraph, replace)
	
graph export "$root\figures\totalEarnByRiskBarGraph.pdf", as(pdf) replace

	
*** FIGURE: Bar Graph of PLSA Savings by Risk Aversion and Prize Type

graph hbar (meanci) invest if (prizeLevel==1 | prizeLevel==2) , ///
	over(prizeLevel,  )  ///
	over(broadly_not_risk_averse, relabel(1 `" "Risk" "Averse" "' 2 `" "Not" "Risk" "Averse" "')) ///
	ytitle("Total Tokens Saved in PLSA", size(large)) ///
	ciline(lcolor(black) lwidth(.5) ) ///
	ylabel(0(10)95) ///
	asyvars /// 
	bar(1, color(red)) bar(2, color(green)) bar(3, color(midblue)) ///
	bargap(10) ///
	intensity(*0.75) ///
	text(2 86 "Low PLSA", place(e) justification(left) size(medium)) ///
	text(2 66 "High PLSA", place(e) justification(left) size(medium)) ///
	text(2 34 "Low PLSA", place(e) justification(left) size(medium)) ///
	text(2 14 "High PLSA", place(e) justification(left) size(medium)) ///
	legend(off) ///
	blabel(bar, format(%9.1f) place(ne)) ///
	name(plsaSaveByRiskBarGraph, replace)
	
graph export "$root\figures\plsaSaveByRiskBarGraph.pdf", as(pdf) replace







*** Figure: Event Study: Amount in Total Savings after incurring shock, split by risk aversion and prize level. Did people save more after being shocked?  
eststo eventStudyAssets: reg totalSave $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*)  ///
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
	name(eventStudyTotalSave, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\eventStudyTotalSave.pdf", as(pdf) replace

estimates clear 



*** Figure: Event Study: Bank Account after incurring shock, split by risk aversion and prize level. Did people increase their safe savings when shocked? 
eststo eventStudyAssets: reg save $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*)  ///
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
	name(eventStudyBankAccount, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)) ///
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\eventStudyBankAccount.pdf", as(pdf) replace

estimates clear 





*** Figure: Event Study: Amount in PLSA after incurring shock, split by risk aversion and prize level. Did people gamble more after being shocked? 
eststo eventStudyAssets: reg invest $highPrizeLeadLag $lowPrizeLeadLag second $controls $periodFE if (prizeLevel==1 | prizeLevel==2) , vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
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
    ) ///
    vertical ///
    yline(0, lcolor(black) lpattern(dash)) ///
    xline(0, lcolor(black) lpattern(dash)) ///
    ylabel(-200(50)50, format(%9.0f)) ///
    xlabel(-9(1)9) ///
    ytitle("Assets (Tokens)") ///
    xtitle("Periods Since Shock") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA") rows(3) position(7) ring(0)) ///
	name(eventStudyPLSA, replace)

addplot: (scatteri 0 -0.8, msymbol(Th) mcolor(blue)) ///
         (scatteri 0 -1, msymbol(Sh) mcolor(green)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\eventStudyPLSA.pdf", as(pdf) replace

estimates clear 


*** FIGURE: Event Study: Assets 
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\eventStudyAssets.pdf", as(pdf) replace








*** FIGURE: Frequency Distribution of incurred shocks 
preserve
collapse (mean) incurexpense, by(Period)
twoway bar incurexpense Period, ///
    xlabel(1(1)10) ///
    ylabel(0(.1).2, format(%9.2f)) ///
    ytitle("Proportion Incurring Expense") ///
    xtitle("Period") ///
    name(expenseFrequency, replace)
graph export "$root\figures\expenseFrequency.pdf", as(pdf) replace
restore






*** FIGURE: Frequency Distribution of risk aversion categories

label define risk_labels 0 "Risk Seeking" 1 "Risk Neutral" 2 "Risk Averse" 3 "Very Risk Averse"
label values riskAversionCategory risk_labels


histogram riskAversionCategory, /// 
	discrete xlabel(0 "Risk Seeking" 1 "Risk Neutral" 2 "Risk Averse" 3 "Very Risk Averse", angle(45)) ///
	xtitle("") /// 
	ytitle("Proportion of Experimental Population") ///
	name(riskAversionFrequency, replace)

graph export "$root\figures\riskAversionFrequency.pdf", as(pdf) replace











*** FIGURE: traditional savings over time, by treatment
eststo saveTimeVarying: reg save $highPrizePeriod $lowPrizePeriod $noPrizePeriod second $controls, vce(cluster UniqueID) nocons

coefplot ///
    (saveTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (saveTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (saveTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(-100(10)100, format(%9.0f)) ///
    xlabel(1(1)10) ///
	yline(0, lcolor(black) lpattern(dash)) ///
    ytitle("Tokens Saved") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(11) ring(0)) ///
	name(bankAccountTimeVarying, replace)
graph export "$root\figures\bankAccountTimeVarying.pdf", as(pdf) replace



























************************************************************************************
*************************** APPENDIX ***********************************************
************************************************************************************



  
*** TABLE: Outcome: Bank Account Balance (Tokens)
eststo save1 : reghdfe save anyPls  $controls , vce(cluster UniqueID)

eststo save2 : reghdfe save anyPls second $controls , vce(cluster UniqueID)

eststo save3 : reghdfe save highPrize lowPrize $controls , vce(cluster UniqueID)

eststo save4 : reghdfe save highPrize lowPrize second $controls ,  vce(cluster UniqueID)

esttab save1 save2 save3 save4 using "$root\tables\TableBankAccountEffect.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)

gen totalSave = save + invest

*** TABLE: Outcome: Total Savings (Tokens)
eststo totalSave1 : reghdfe totalSave anyPls  $controls , vce(cluster UniqueID)

eststo totalSave2 : reghdfe totalSave anyPls second $controls , vce(cluster UniqueID)

eststo totalSave3 : reghdfe totalSave highPrize lowPrize $controls , vce(cluster UniqueID)

eststo totalSave4 : reghdfe totalSave highPrize lowPrize second $controls ,  vce(cluster UniqueID)

esttab totalSave1 totalSave2 totalSave3 totalSave4 using "$root\tables\TableTotalSaveEffect.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)


*** TABLE: Outcome: Total Earnings ($)
eststo earnings1 : reghdfe totalEarn anyPls  $controls , vce(cluster UniqueID)

eststo earnings2 : reghdfe totalEarn anyPls second $controls , vce(cluster UniqueID)

eststo earnings3 : reghdfe totalEarn highPrize lowPrize $controls , vce(cluster UniqueID)

eststo earnings4 : reghdfe totalEarn highPrize lowPrize second $controls ,  vce(cluster UniqueID)

esttab earnings1 earnings2 earnings3 earnings4 using "$root\tables\TableEarningsEffect.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)



*** FIGURE: Event Study: Deviations from optimality (tokens) 
* How did a shock alter behavior, relative to optimality benchmark?
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyOptimality, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\eventStudyOptimality.pdf", as(pdf) replace
*** TABLE (APPENDIX): Event Study: Deviations from optimality (tokens) 



*** broken event study table

eststo eventStudyAssetsHighPrize: qui reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 
eststo eventStudyAssetsLowPrize: qui reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 
eststo eventStudyAssetsNoPrize: qui reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second $controls $periodFE, vce(cluster UniqueID) 


esttab eventStudyAssetsHighPrize eventStudyAssetsLowPrize eventStudyAssetsNoPrize ///
	using "$root\tables\eventStudyAssets.tex", replace ///
	label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) ///
	collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) ///
	style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide ///
	keep(period* second $controls) ///
    order(periodLead9 periodLead8 periodLead7 periodLead6 periodLead5 periodLead4 periodLead3 periodLead2 periodLead0 ///
          periodLag1 periodLag2 periodLag3 periodLag4 periodLag5 periodLag6 periodLag7 periodLag8 periodLag9 ///
          second $controls) ///
    coeflabels(periodLead9 "Lead 9" periodLead8 "Lead 8" periodLead7 "Lead 7" periodLead6 "Lead 6" ///
              periodLead5 "Lead 5" periodLead4 "Lead 4" periodLead3 "Lead 3" periodLead2 "Lead 2" ///
              periodLead0 "Contemporaneous" ///
              periodLag1 "Lag 1" periodLag2 "Lag 2" periodLag3 "Lag 3" periodLag4 "Lag 4" ///
              periodLag5 "Lag 5" periodLag6 "Lag 6" periodLag7 "Lag 7" periodLag8 "Lag 8" periodLag9 "Lag 9") ///
    mtitles("High Prize PLSA" "Low Prize PLSA" "No PLSA") 
*** Note to me: my current problem is creating the event study table in such a way that the rows are leads / lags and the columns are each treatment. I've created separate models for each treatment, but each model contains all 30 variables. estimates rename is not a real command, but was suggested by Claude. 





*** FIGURE: MPC Error (%) over time, by treatment
eststo mpcErrorTimeVarying: reg mpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod second $controls, vce(cluster UniqueID) nocons

coefplot ///
    (mpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (mpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (mpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(-.4(.1).4, format(%9.2f)) ///
    xlabel(1(1)10) ///
	yline(0, lcolor(black) lpattern(dash)) ///
    ytitle("Deviation from Optimality (MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
	name(mpcErrorTimeVarying, replace)
graph export "$root\figures\mpcErrorTimeVarying.pdf", as(pdf) replace


*** TABLE (APPENDIX): MPC Error (%) over time, by treatment
esttab  using "$root\tables\appendixTableBorrow.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide 
*keep(anyPls second highPrize lowPrize _cons)


*** FIGURE: Absolute MPC Error (%) over time, by treatment
eststo absMpcErrorTimeVarying: reg absMpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod second $controls, vce(cluster UniqueID) nocons

coefplot ///
    (absMpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (absMpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (absMpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(0(.1).6, format(%9.2f)) ///
    xlabel(1(1)10) ///
    ytitle("Deviation from Optimality (Abs. MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(10) ring(0)) ///
	name(timeVarying, replace)
graph export "$root\figures\absMpcErrorTimeVarying.pdf", as(pdf) replace




*** AppendixNoControls

************************** Tables **************************************************

*** TABLE: Outcome: Absolute MPC Error (%)

eststo absMpcError1: reghdfe absMpcError anyPls  , vce(cluster UniqueID)

eststo absMpcError2:  reghdfe absMpcError anyPls second   , vce(cluster UniqueID)

eststo absMpcError3: reghdfe absMpcError highPrize lowPrize  , vce(cluster UniqueID)

eststo absMpcError4: reghdfe absMpcError highPrize lowPrize second  , vce(cluster UniqueID)

esttab absMpcError1 absMpcError2 absMpcError3 absMpcError4 using "$root\tables\AppendixNoControlsTableAbsMpcError.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)



  
*** TABLE: Outcome: Total Earnings ($)
eststo earnings1 : reghdfe totalEarn anyPls   , vce(cluster UniqueID)

eststo earnings2 : reghdfe totalEarn anyPls second  , vce(cluster UniqueID)

eststo earnings3 : reghdfe totalEarn highPrize lowPrize  , vce(cluster UniqueID)

eststo earnings4 : reghdfe totalEarn highPrize lowPrize second  ,  vce(cluster UniqueID)

esttab earnings1 earnings2 earnings3 earnings4 using "$root\tables\AppendixNoControlsTableEarningsEffect.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)



*** TABLE: Outcome: Assets (tokens) at time of shock
*To what extent has access to a PLSA generated additional savings at the time of a shock?
eststo assets1: reg assets anyPls    if incurexpense == 1, vce(cluster UniqueID)
eststo assets2: reg assets anyPls second   if incurexpense == 1, vce(cluster UniqueID)

eststo assets3: reg assets highPrize lowPrize    if incurexpense == 1, vce(cluster UniqueID)

eststo assets4: reg assets highPrize lowPrize second   if incurexpense == 1, vce(cluster UniqueID)


esttab assets1 assets2 assets3 assets4 using "$root\tables\AppendixNoControlsTableAssets.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)

estimates clear 

*** TABLE: Outcome: Probability of borrowing when shocked
* What is the effect of PLSA on the probability that someone had to borrow when hit with a shock?
eststo borrow1: reg borrow anyPls  if incurexpense==1, vce(cluster UniqueID)

eststo borrow2: reg borrow anyPls second  if incurexpense==1, vce(cluster UniqueID)

eststo borrow3: reg borrow highPrize lowPrize  if incurexpense==1, vce(cluster UniqueID)

eststo borrow4: reg borrow highPrize lowPrize second   if incurexpense==1, vce(cluster UniqueID)

esttab borrow1 borrow2 borrow3 borrow4 using "$root\tables\AppendixNoControlsTableBorrow.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls second highPrize lowPrize _cons)



estimates clear 

label var assets "Assets"
label var save "Standard Savings"
label var invest "PLSA Savings"
label var consume "Tokens Consumed"
label var optimalConsume "Optimal Consumption"
label var consumptionError "Dev. from Optimal Cons."
label var absMpcError "Abs. MPC Error"
label var incurexpense "Expense Incurred"
label var female "Female"
************************** Figures **************************************************
*** FIGURE: MPC Error (%) over time, by treatment
eststo mpcErrorTimeVarying: reg mpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod second , vce(cluster UniqueID) nocons

coefplot ///
    (mpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (mpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (mpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(-.4(.1).4, format(%9.2f)) ///
    xlabel(1(1)10) ///
	yline(0, lcolor(black) lpattern(dash)) ///
    ytitle("Deviation from Optimality (MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
	name(mpcErrorTimeVarying, replace)
graph export "$root\figures\AppendixNoControlsmpcErrorTimeVarying.pdf", as(pdf) replace


*** FIGURE: Absolute MPC Error (%) over time, by treatment
eststo absMpcErrorTimeVarying: reg absMpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod second , vce(cluster UniqueID) nocons

coefplot ///
    (absMpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (absMpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (absMpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(0(.1).6, format(%9.2f)) ///
    xlabel(1(1)10) ///
    ytitle("Deviation from Optimality (Abs. MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(11) ring(0)) ///
	name(timeVarying, replace)
graph export "$root\figures\AppendixNoControlsabsMpcErrorTimeVarying.pdf", as(pdf) replace


*** FIGURE: Event Study: Assets 
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second  $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\AppendixNoControlseventStudyAssets.pdf", as(pdf) replace






*** FIGURE: Event Study: Deviations from optimality (tokens) 
* How did a shock alter behavior, relative to optimality benchmark?
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag second  $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyOptimality, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\AppendixNoControlseventStudyOptimality.pdf", as(pdf) replace




















*** FIRST SEQUENCE ONLY 
*** AppendixFirstSequenceOnly
preserve 
drop if second==1
************************** Tables **************************************************

*** TABLE: Outcome: Absolute MPC Error (%)

eststo absMpcError1: reghdfe absMpcError anyPls $controls , vce(cluster UniqueID)


eststo absMpcError3: reghdfe absMpcError highPrize lowPrize $controls , vce(cluster UniqueID)


esttab absMpcError1  absMpcError3  using "$root\tables\AppendixFirstSequenceOnlyTableAbsMpcError.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)



  
*** TABLE: Outcome: Total Earnings ($)
eststo earnings1 : reghdfe totalEarn anyPls  $controls , vce(cluster UniqueID)


eststo earnings3 : reghdfe totalEarn highPrize lowPrize $controls , vce(cluster UniqueID)


esttab earnings1  earnings3  using "$root\tables\AppendixFirstSequenceOnlyTableEarningsEffect.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)



*** TABLE: Outcome: Assets (tokens) at time of shock
*To what extent has access to a PLSA generated additional savings at the time of a shock?
eststo assets1: reg assets anyPls  $controls  if incurexpense == 1, vce(cluster UniqueID)

eststo assets3: reg assets highPrize lowPrize  $controls  if incurexpense == 1, vce(cluster UniqueID)



esttab assets1  assets3  using "$root\tables\AppendixFirstSequenceOnlyTableAssets.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)

estimates clear 

*** TABLE: Outcome: Probability of borrowing when shocked
* What is the effect of PLSA on the probability that someone had to borrow when hit with a shock?
eststo borrow1: reg borrow anyPls $controls if incurexpense==1, vce(cluster UniqueID)


eststo borrow3: reg borrow highPrize lowPrize $controls if incurexpense==1, vce(cluster UniqueID)


esttab borrow1  borrow3  using "$root\tables\AppendixFirstSequenceOnlyTableBorrow.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)



estimates clear 



************************** Figures **************************************************

*** FIGURE: MPC Error (%) over time, by treatment
eststo mpcErrorTimeVarying: reg mpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod  $controls, vce(cluster UniqueID) nocons

coefplot ///
    (mpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (mpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (mpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(-.4(.1).4, format(%9.2f)) ///
    xlabel(1(1)10) ///
	yline(0, lcolor(black) lpattern(dash)) ///
    ytitle("Deviation from Optimality (MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
	name(mpcErrorTimeVarying, replace)
graph export "$root\figures\AppendixFirstSequenceOnlympcErrorTimeVarying.pdf", as(pdf) replace


*** FIGURE: Absolute MPC Error (%) over time, by treatment
eststo absMpcErrorTimeVarying: reg absMpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod  $controls, vce(cluster UniqueID) nocons

coefplot ///
    (absMpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (absMpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (absMpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(0(.1).6, format(%9.2f)) ///
    xlabel(1(1)10) ///
    ytitle("Deviation from Optimality (Abs. MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(11) ring(0)) ///
	name(timeVarying, replace)
graph export "$root\figures\AppendixFirstSequenceOnlyabsMpcErrorTimeVarying.pdf", as(pdf) replace


*** FIGURE: Event Study: Assets 
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag  $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\AppendixFirstSequenceOnlyeventStudyAssets.pdf", as(pdf) replace



*** FIGURE: Event Study: Deviations from optimality (tokens) 
* How did a shock alter behavior, relative to optimality benchmark?
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag  $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyOptimality, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\AppendixFirstSequenceOnlyeventStudyOptimality.pdf", as(pdf) replace

restore







preserve 
drop if second==0

*** SECOND SEQUENCE ONLY 
*** AppendixSecondSequenceOnly


************************** Tables **************************************************

*** TABLE: Outcome: Absolute MPC Error (%)

eststo absMpcError1: reghdfe absMpcError anyPls $controls , vce(cluster UniqueID)


eststo absMpcError3: reghdfe absMpcError highPrize lowPrize $controls , vce(cluster UniqueID)


esttab absMpcError1  absMpcError3  using "$root\tables\AppendixSecondSequenceOnlyTableAbsMpcError.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)



  
*** TABLE: Outcome: Total Earnings ($)
eststo earnings1 : reghdfe totalEarn anyPls  $controls , vce(cluster UniqueID)


eststo earnings3 : reghdfe totalEarn highPrize lowPrize $controls , vce(cluster UniqueID)


esttab earnings1  earnings3  using "$root\tables\AppendixSecondSequenceOnlyTableEarningsEffect.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)



*** TABLE: Outcome: Assets (tokens) at time of shock
*To what extent has access to a PLSA generated additional savings at the time of a shock?
eststo assets1: reg assets anyPls  $controls  if incurexpense == 1, vce(cluster UniqueID)

eststo assets3: reg assets highPrize lowPrize  $controls  if incurexpense == 1, vce(cluster UniqueID)



esttab assets1  assets3  using "$root\tables\AppendixSecondSequenceOnlyTableAssets.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)

estimates clear 

*** TABLE: Outcome: Probability of borrowing when shocked
* What is the effect of PLSA on the probability that someone had to borrow when hit with a shock?
eststo borrow1: reg borrow anyPls $controls if incurexpense==1, vce(cluster UniqueID)


eststo borrow3: reg borrow highPrize lowPrize $controls if incurexpense==1, vce(cluster UniqueID)


esttab borrow1  borrow3  using "$root\tables\AppendixSecondSequenceOnlyTableBorrow.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide keep(anyPls  highPrize lowPrize _cons)



estimates clear 



************************** Figures **************************************************

*** FIGURE: MPC Error (%) over time, by treatment
eststo mpcErrorTimeVarying: reg mpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod  $controls, vce(cluster UniqueID) nocons

coefplot ///
    (mpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (mpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (mpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(-.4(.1).4, format(%9.2f)) ///
    xlabel(1(1)10) ///
	yline(0, lcolor(black) lpattern(dash)) ///
    ytitle("Deviation from Optimality (MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) ///
	name(mpcErrorTimeVarying, replace)
graph export "$root\figures\AppendixSecondSequenceOnlympcErrorTimeVarying.pdf", as(pdf) replace


*** FIGURE: Absolute MPC Error (%) over time, by treatment
eststo absMpcErrorTimeVarying: reg absMpcError $highPrizePeriod $lowPrizePeriod $noPrizePeriod  $controls, vce(cluster UniqueID) nocons

coefplot ///
    (absMpcErrorTimeVarying, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (absMpcErrorTimeVarying, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (absMpcErrorTimeVarying, keep(noPrize*)  ///
           label("No PLSA") msymbol(Oh) mcolor(red) ciopts(recast(rcap) lcolor(red)) offset(-0.15)), ///
	relocate( ///
		highPrizePeriod1=1 highPrizePeriod2=2 highPrizePeriod3=3 highPrizePeriod4=4 highPrizePeriod5=5 ///
		highPrizePeriod6=6 highPrizePeriod7=7 highPrizePeriod8=8 highPrizePeriod9=9 highPrizePeriod10=10 ///
		lowPrizePeriod1=1 lowPrizePeriod2=2 lowPrizePeriod3=3 lowPrizePeriod4=4 lowPrizePeriod5=5 ///
		lowPrizePeriod6=6 lowPrizePeriod7=7 lowPrizePeriod8=8 lowPrizePeriod9=9 lowPrizePeriod10=10 ///
		noPrizePeriod1=1 noPrizePeriod2=2 noPrizePeriod3=3 noPrizePeriod4=4 noPrizePeriod5=5 ///
		noPrizePeriod6=6 noPrizePeriod7=7 noPrizePeriod8=8 noPrizePeriod9=9 noPrizePeriod10=10 ///
    ) ///
    vertical ///
    ylabel(0(.1).6, format(%9.2f)) ///
    xlabel(1(1)10) ///
    ytitle("Deviation from Optimality (Abs. MPC Error)") ///
    xtitle("Period") ///
    legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(11) ring(0)) ///
	name(timeVarying, replace)
graph export "$root\figures\AppendixSecondSequenceOnlyabsMpcErrorTimeVarying.pdf", as(pdf) replace


*** FIGURE: Event Study: Assets 
eststo eventStudyAssets: reg assets $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag  $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyAssets, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyAssets, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyAssets, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\AppendixSecondSequenceOnlyeventStudyAssets.pdf", as(pdf) replace



*** FIGURE: Event Study: Deviations from optimality (tokens) 
* How did a shock alter behavior, relative to optimality benchmark?
eststo eventStudyOptimality: reg consumptionError $highPrizeLeadLag $lowPrizeLeadLag $noPrizeLeadLag  $controls $periodFE, vce(cluster UniqueID) 
* Create the plot with all three "models"
coefplot ///
    (eventStudyOptimality, keep(highPrize*)  ///
           label("High Prize PLSA") msymbol(Th) mcolor(blue) ciopts(recast(rcap) lcolor(blue)) offset(0.15)) ///
    (eventStudyOptimality, keep(lowPrize*)  ///
           label("Low Prize PLSA") msymbol(Sh) mcolor(green) ciopts(recast(rcap) lcolor(green)) offset(0)) ///
    (eventStudyOptimality, keep(noPrize*)  ///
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
         (scatteri 0 -1.2, msymbol(Oh) mcolor(red)), norescaling legend(order(2 "High Prize PLSA" 4 "Low Prize PLSA" 6 "No PLSA") rows(3) position(7) ring(0)) 
graph export "$root\figures\AppendixSecondSequenceOnlyeventStudyOptimality.pdf", as(pdf) replace






restore 












































save "..\data\subjects.dta", replace 



