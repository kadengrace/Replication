
clear all
*log using "D:\pls\stata\log.txt", replace text

cd "C:\Users\Kaden\Desktop\research\pls\stata\do"

import excel using "..\data\pilot_subjects.xlsx", firstrow 

save "..\data\subjects.dta", replace 

use "..\data\subjects.dta"


* Keep only the specified variables
keep Period Subject assets save invest consume TotalProfit incurexpense  debt win

// Reorder variables
order Period Subject assets save invest consume TotalProfit incurexpense debt win
xtset Subject Period

// Drop observations where Subject is equal to 4 or 5, these two subjects did not consume any tokens
drop if Subject == 4 | Subject == 5

// Calculate average values by Period
egen avg_assets = mean(assets), by(Period)
egen avg_consume = mean(consume), by(Period)
egen avg_invest = mean(invest), by(Period)
egen avg_save = mean(save), by(Period)

// Create a line graph
twoway (line avg_assets Period, sort) (line avg_consume Period, sort) xtitle("Period") ytitle("Tokens") legend(label(1 "Assets") label(2 "Consume"))





// Save the graph as a PNG file
graph export "..\output\averages.png", replace

* create var ever_expense if subject ever incurred the expense
by Subject: egen ever_expense = max(incurexpense)

* create var total_expense for total number of expenses incurred
by Subject: egen total_expense = total(incurexpense)

* create var thusfar_expense for total expenses up to this period
by Subject: gen thusfar_expense = sum(incurexpense)

* create var shocked for if the subject has incurred the expense at least once
by Subject: gen shocked = (thusfar_expense >0)

* create var ever_win if subject ever won the lottery
by Subject: egen ever_win = max(win)

* create var total_win for total number of lotteries won
by Subject: egen total_win = total(win)

* create var thusfar_win for total lottery wins up to this period
by Subject: gen thusfar_win = sum(win)

* create var won for if the subject has won the lottery at least once
by Subject: gen won = (thusfar_win >0)

* define first_shock as the period of the first expense (using some creative syntax)
by Subject: egen first_shock  = min(100*(1-shocked) + Period * shocked)
by Subject: gen period_since_shock = Period-first_shock

* event study for incurring the expense 
* estimation window before the shock
by Subject: gen pre_shock_window = (period_since_shock <= -1)
* shock window is 0 period before and 5 periods after

by Subject: gen shock_window = (period_since_shock >=-1 & period_since_shock <=7)
gen Period_squared = Period*Period*Period
gen assets_squared = assets*assets
*estimate consumption before shock period and predict consumption based on that estimation
gen predicted_consume = consume
forvalues Subject = 1/22 {
	reg consume Period assets Period_squared if pre_shock_window == 1 & Period <=19
	predict p 
	replace predicted_consume = p if shock_window ==1
	drop p
}

* create var abnormal_consume as the change from predicted consumption to true consumption after shock
gen abnormal_consume = consume - predicted_consume 

ciplot abnormal_consume if ever_expense ==1 & period_since_shock >= -1 & period_since_shock <=7, by(period_since_shock) level(90) xtitle("Periods Since Shock") ytitle("Change in Consumption (tokens)") xlabel(2 "-1" 5 "Shock" 8 "1" 11 "2" 14 "3" 17 "4" 20 "5" 23 "6" 26 "7") ylabel(, angle(horizontal))  note(" ")  yline(0)

graph export "consume_shock_event_study.png", replace

********************************************************
*** similarly, create an event study for savings and PLS investment ***

*estimate save before shock period and predict save based on that estimation
gen predicted_save = save
forvalues Subject = 1/22 {
	reg save Period assets Period_squared if pre_shock_window == 1 & Period <=19
	predict p 
	replace predicted_save = p if shock_window ==1
	drop p
}

* create var abnormal_consume as the change from predicted consumption to true consumption after shock
gen abnormal_save = save - predicted_save 

ciplot abnormal_save if ever_expense ==1 & period_since_shock >= -1 & period_since_shock <=7, by(period_since_shock) level(90) xtitle("Periods Since Shock") ytitle("Change in Standard Saving (tokens)") xlabel(2 "-1" 5 "Shock" 8 "1" 11 "2" 14 "3" 17 "4" 20 "5" 23 "6" 26 "7") ylabel(, angle(horizontal))  note(" ")  yline(0)

graph export "save_shock_event_study.png", replace



*estimate invest before shock period and predict invest based on that estimation
gen predicted_invest = invest
forvalues Subject = 1/22 {
	reg invest Period assets Period_squared if pre_shock_window == 1 & Period <=19
	predict p 
	replace predicted_invest = p if shock_window ==1
	drop p
}

* create var abnormal_consume as the change from predicted consumption to true consumption after shock
gen abnormal_invest = invest - predicted_invest 

ciplot abnormal_invest if ever_expense ==1 & period_since_shock >= -1 & period_since_shock <=7, by(period_since_shock) level(90) xtitle("Periods Since Shock") ytitle("Change in PLS Investment (tokens)") xlabel(2 "-1" 5 "Shock" 8 "1" 11 "2" 14 "3" 17 "4" 20 "5" 23 "6" 26 "7") ylabel(, angle(horizontal))  note(" ")  yline(0)

graph export "pls_shock_event_study.png", replace










 *log close 