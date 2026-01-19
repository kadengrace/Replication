clear all
capture cd "C:\Users\Kaden\Desktop\research\pls\stata\do"

use "..\data\april_subjects.dta"

*** Power analysis using data from the April 24, 2024 pilot session. 
* Note: Due to the instructions, it was unclear to subjects what they should do in Period 10. This caused an artificially high variance of behavior in that period. The instructions have been revised to clear up this oversight.

*** MDE of 10%: 
* Separate the variation by the two treatments conducted, analyzing separately.  
by Treatment, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.1, sd1(.320863) sd2(.2472756)

* Analyze using the higher standard deviation of the two treatments
by Treatment, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.1, sd(.320863)

* Lowest power: Use the absolute highest standard deviation (from Treatment 4, Period 9)
by Treatment Period, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.1, sd(.3816929)



*** MDE of 15%: 
* Separate the variation by the two treatments conducted, analyzing separately.  
by Treatment, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.15, sd1(.320863) sd2(.2472756)

* Analyze using the higher standard deviation of the two treatments
by Treatment, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.15, sd(.320863)

* Lowest power: Use the absolute highest standard deviation (from Treatment 4, Period 9)
by Treatment Period, sort: sum abs_mpc_error if Period !=10
power twomeans 0 0.15, sd(.3816929)
