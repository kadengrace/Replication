clear all


capture cd "C:\Users\Kaden\Desktop\research\pls\stata\do"

import delimited using "..\..\matlab\output\april_pilot_data1.csv", case(preserve)
save "..\data\april_subjects1.dta", replace 
import delimited using "..\..\matlab\output\april_pilot_data2.csv", case(preserve) clear
save "..\data\april_subjects2.dta", replace 
use "..\data\april_subjects1.dta"
append using "..\data\april_subjects2.dta"

xtset Subject original_Period

gen consumption_error = consume - optimal_consumption
gen mpc_error = observed_mpc - optimal_mpc
egen avg_error = mean(consumption_error), by(Period)
gen avg_mpc_error = .
egen avg_mpc_error1 = mean(mpc_error) if Treatment ==4, by(Period) 
egen avg_mpc_error2 = mean(mpc_error) if Treatment ==6, by(Period) 
replace avg_mpc_error = avg_mpc_error1 if Treatment ==4
replace avg_mpc_error = avg_mpc_error2 if Treatment ==6
drop avg_mpc_error1
drop avg_mpc_error2

gen treat_with_pls = (Treatment==6)
gen abs_mpc_error = abs(mpc_error)
gen second = (original_Period > 10)


drop asset_index 
// Reorder variables
order Period Subject assets save invest consume optimal_consumption consumption_error observed_mpc optimal_mpc TotalProfit incurexpense win


label var Subject "Subject number within session"
label var assets "number of tokens at beginning of period"
label var save "tokens saved in standard savings"
label var invest "tokens saved in PLS"
label var consume "tokens converted to dollars (levels)"
label var optimal_mpc "optimal choice given the subject's assets (%)"
label var mpc_error "gap between observed and optimal behavior (%)"
label var TotalProfit "earnings so far"
label var incurexpense "=1 if shocked this period"
label var win "=1 if win PLS this period"
label var income "income this period"
label var rate "interest rate"
label var R "CARA risk aversion parameter"
label var probexp "probability of shock" 
label var expense "amount of shock" 
label var Treatment "Treatment number being run"
label var consumption_error "gap between observed and optimal behavior (levels)"
label var optimal_consumption "optimal choice given the subject's assets (levels)"
label var observed_mpc "tokens converted to dollars (%)"
label var maxconvert "maximum dollars able to be earned per period"
label var prize "size of PLS prize in tokens, =1 if no PLS offered"
label var original_Period "period the subject actually played this round in the experiment"
label var Period "Period from 1-10, regardless of played first or second"
label var treat_with_pls "Treat"
label var abs_mpc_error "Main outcome variable, absolute value of deviation from optimality (%)" 
label var second "Second"
save "..\data\april_subjects.dta", replace 

* Graph average assets and consumption against a monte-carlo simulated optimal path
twoway (line avg_assets Period, sort color(blue)) (line avg_consume Period, sort color(green)) (scatter Sim_Assets Period, sort color(blue) msymbol(triangle_hollow)) (scatter Sim_Consumption Period, sort color(green) msymbol(circle_hollow)), xtitle("Period") ytitle("Tokens") legend(label(1 "Average Assets") label(2 "Average Observed Consumption") label(3 "Optimal Assets") label(4 "Optimal Consumption") ring(0) bplacement(nwest))
graph export ..\output\averages.png, as(png) replace


* Graph average error across periods
twoway (spike avg_mpc_error Period if Treatment==4, sort color(red) lpattern(dash)), yline(0) yscale(range(-0.5 0.5)) xtitle("Period") ytitle("MPC Error") legend(label(1 "Average MPC Error") )
graph export ..\output\avg_mpc_error_nopls.pdf, as(pdf) replace

* Graph average error across periods
twoway (spike avg_mpc_error Period if Treatment==6, sort color(red) lpattern(dash)), yline(0) yscale(range(-0.5 0.5)) xtitle("Period") ytitle("MPC Error") legend(label(1 "Average MPC Error") )
graph export ..\output\avg_mpc_error_pls.pdf, as(pdf) replace

* Create subject graphs of optimality vs. observed behavior


preserve 
forvalues sub =1/24 {
twoway (line observed_mpc Period if Treatment==6, sort color(black) lwidth(thick)) (scatter optimal_mpc Period if Treatment==6, sort msymbol(circle_hollow) mcolor(green)) (pcspike observed_mpc Period optimal_mpc Period if Treatment==6, sort lpattern(dash) color(red)) if Subject == `sub',  xtitle("Period") ytitle("MPC") legend( label(1 "Observed MPC") label(2 "Optimal MPC")label(3 "Error") c(3) pos(6) span) name(Subject_mpc_`sub') title(Subject `sub') 
graph export ..\output\subject_mpc_graphs\pls\Subject_mpc_`sub'.pdf, as(pdf) replace

}
restore

preserve 
forvalues sub =1/24 {
twoway (line observed_mpc Period if Treatment==4, sort color(black) lwidth(thick)) (scatter optimal_mpc Period if Treatment==4, sort msymbol(circle_hollow) mcolor(green)) (pcspike observed_mpc Period optimal_mpc Period if Treatment==4, sort lpattern(dash) color(red)) if Subject == `sub',  xtitle("Period") ytitle("MPC") legend( label(1 "Observed MPC") label(2 "Optimal MPC")label(3 "Error") c(3) pos(6) span) name(Subject_mpc_`sub'_nopls) title(Subject `sub' No PLS) 
graph export ..\output\subject_mpc_graphs\no_pls\Subject_mpc_`sub'.pdf, as(pdf) replace

}
restore


gen treat_second = treat_with_pls*second
eststo: reghdfe abs_mpc_error treat_with_pls second, absorb( Period Subject ) vce(cluster Subject)

reghdfe abs_mpc_error treat_with_pls second, absorb( Period ) vce(cluster Subject)
* include time trend interacted with treatment dummy to allow for differences in treatment effect over time 
* i could just do ols on treatment variable, but i care about the dynamic effects so let's estimate those 
* what are the lowest powered comparisons? make those sufficiently powered. 
* treatment for a particular period ^^ 
* two sample t-test
* usethe highest varianced period (the WORST one). 
* for each period, compute st dev. sum abs_mpc_error if Period == _ & Treatment ==4
* either pick the biggest st dev, but it would be ok to take the average as well. 
* power twomeans 
* MDE is chosen, say 0.1 or 0.05. don't pick the effect size from the FE regression, because I don't want to "believe" that mean.
 * could take average st dev from treatment 4 and treatment 6
 * k and m are units and obs per unit (or maybe that's backwards) 
 
 
 * between subjects is lower power, so let's test that. I would be comparing st dev per period regardless of order. i can plug in either the sd from the sum command, or sum by treatment and use sd1 and sd2
 
 * the weakest power test is the one with the least syntax!
 
 
 ******* use as outcome variable the welfare effect (instantaneous and cumulative, preferred cumulative) *********

 *** cumulative loss takes into account the end of game problems from not having enough savings 
* recall that testing a parameter on the boundary of its parameter space (error can never be non-negative, so testing it ==0 is problematic), so technically the right option is a lagrange multiplier test. don't worry about it for now, but bootstrap the distribution of the test statistic where for each bootstrap sample, compute the t-stat, then based on that distribution get a critical value. 


esttab using "..\output\Table1.tex", replace label cells(b(star fmt(4)) se(par fmt(4)) N) stats(N, fmt(0)) collabels(,none) mlabels(,none) varwidth(16) modelwidth(10) style(tex) starl(* 0.10 ** 0.05 *** 0.01) booktabs wide

estimates clear




by Treatment Period, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.1, sd(.320863)

by Treatment, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.1, sd1(.320863) sd2(.2472756)

by Treatment Period, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.1, sd(.3816929)
*** 























