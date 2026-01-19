clear all


cd "C:\Users\Kaden\Desktop\research\pls\stata\do"

import delimited using "..\..\matlab\output\data.csv", case(preserve)
xtset Subject Period

gen consumption_error = consume - optimal_consumption
gen mpc_error = observed_mpc - optimal_mpc
egen avg_error = mean(consumption_error), by(Period)
egen avg_mpc_error = mean(mpc_error), by(Period)

drop asset_index 
// Reorder variables
order Period Subject assets save invest consume optimal_consumption consumption_error observed_mpc optimal_mpc TotalProfit incurexpense debt win


label var Subject "Subject number within session"
label var assets "number of tokens at beginning of period"
label var save "tokens saved in standard savings"
label var invest "tokens saved in PLS"
label var consume "tokens converted to dollars"
label var optimal_consumption "optimal choice given the subject's assets"
label var consumption_error "gap between observed and optimal behavior"
label var TotalProfit "earnings so far"
label var incurexpense "=1 if shocked this period"
label var debt "amount of debt in period"
label var win "=1 if win PLS this period"
label var income "income this period"
label var rate "interest rate"
label var R "CARA risk aversion parameter"
label var probexp "probability of shock" 
label var expense "amount of shock" 


// Drop observations where Subject is equal to 4 or 5, these two subjects did not consume any tokens
drop if Subject == 4 | Subject == 5


save "..\data\subjects.dta", replace 
import delimited using "..\..\matlab\output\simulation_results.csv", clear
rename v1 Period
rename v2 Sim_Assets
rename v3 Sim_Consumption
save "..\data\simulation_results.dta", replace
joinby Period using "..\data\subjects.dta"

xtset Subject Period
keep if Period<=Period[_N-1]
// Calculate average values by Period
egen avg_assets = mean(assets), by(Period)
egen avg_consume = mean(consume), by(Period)


* Graph average assets and consumption against a monte-carlo simulated optimal path
twoway (line avg_assets Period, sort color(blue)) (line avg_consume Period, sort color(green)) (scatter Sim_Assets Period, sort color(blue) msymbol(triangle_hollow)) (scatter Sim_Consumption Period, sort color(green) msymbol(circle_hollow)), xtitle("Period") ytitle("Tokens") legend(label(1 "Average Assets") label(2 "Average Observed Consumption") label(3 "Optimal Assets") label(4 "Optimal Consumption") ring(0) bplacement(nwest))
graph export ..\output\averages.png, as(png) replace


* Graph average error across periods
twoway (spike avg_mpc_error Period, sort color(red) lpattern(dash)), yline(0) yscale(range(-0.2 0.2)) xtitle("Period") ytitle("Tokens") legend(label(1 "Average Consumption Error") )
graph export ..\output\avg_mpc_error.png, as(png) replace

* Create subject graphs of optimality vs. observed behavior

preserve 
forvalues sub =1/22 {
twoway (line consume Period, sort color(black) lwidth(thick)) (scatter optimal_consumption Period, sort msymbol(circle_hollow) mcolor(green)) (pcspike consume Period optimal_consumption Period, sort lpattern(dash) color(red)) if Subject == `sub',  xtitle("Period") ytitle("Tokens") legend( label(1 "Observed Consumption") label(2 "Optimal Consumption")label(3 "Error") c(3) pos(6) span) name(Subject`sub') title(Subject `sub') 
graph export ..\output\subject_consumption_graphs\Subject`sub'.png, replace

}
restore
 
grc1leg Subject7 Subject12 Subject14 Subject16, ycommon imargin(zero) legendfrom(Subject7) span 
graph export ..\output\selected_consumption_subjects.png, as(png) replace

preserve 
forvalues sub =1/22 {
twoway (line observed_mpc Period, sort color(black) lwidth(thick)) (scatter optimal_mpc Period, sort msymbol(circle_hollow) mcolor(green)) (pcspike observed_mpc Period optimal_mpc Period, sort lpattern(dash) color(red)) if Subject == `sub',  xtitle("Period") ytitle("MPC") legend( label(1 "Observed MPC") label(2 "Optimal MPC")label(3 "Error") c(3) pos(6) span) name(Subject_mpc_`sub') title(Subject `sub') 
graph export ..\output\subject_mpc_graphs\Subject_mpc_`sub'.png, replace

}
restore

grc1leg Subject_mpc_7 Subject_mpc_12 Subject_mpc_14 Subject_mpc_16, ycommon imargin(zero) legendfrom(Subject_mpc_7) span 
graph export ..\output\selected_mpc_subjects.png, as(png) replace

* Bin the data into 2-period bins and calculate the mean and sd of error to use in simulations. 
gen halfperiod = floor((Period +1) /2)
by halfperiod, sort: sum mpc_error

























