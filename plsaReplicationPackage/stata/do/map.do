
* Step 3: Create a dataset with legality of PLS accounts
clear

shp2dta using "..\data\maps\cb_2018_us_state_500k\cb_2018_us_state_500k.shp", database("..\data\maps\state_data.dta") coordinates("..\data\maps\state_coord.dta") genid(id_state) replace
use "..\data\maps\state_data.dta"
destring STATEFP, replace
drop if STATEFP>56 | STATEFP==2 | STATEFP==15

gen legal_pls = .

* Step 2: Replace with 1 for states where PLS is legal
replace legal_pls = 1 if inlist(STATEFP, 1, 5, 6, 9, 10, 12, 15, 17, 18, 20, 21, 23, 24, 25, 26, 27, 29, 30, 31, 34, 36, 40, 41, 45, 48, 49, 51, 53, 55)
* Alabama (01), Arkansas (05), California (06), Connecticut (09), Delaware (10), Florida (12), Hawaii (15), Illinois (17), Indiana (18), 
* Kansas (20), Kentucky (21), Maine (23), Maryland (24), Massachusetts (25), Michigan (26), Minnesota (27), Missouri (29), 
* Montana (30), Nebraska (31), New Jersey (34), New York (36), Oklahoma (40), Oregon (41), South Carolina (45), Texas (48), 
* Utah (49), Virginia (51), Washington (53), Wisconsin (55)

* Step 3: Replace with 2 for states where PLS is legal only for credit unions
replace legal_pls = 2 if inlist(STATEFP, 4, 22, 37, 39, 44)
* Arizona (04), Louisiana (22), North Carolina (37), Ohio (39), Rhode Island (44)

sort legal_pls STATEFP 
br STATEFP id_state NAME legal_pls

* Generate the map with corrected colors and legend
spmap legal_pls using "..\data\maps\state_coord.dta", id(id_state) ///
    clmethod(unique) ///
    fcolor(black brown blue) ///  /* Black = Illegal, Brown = Legal, Blue = Legal for Credit Unions */
    ocolor(white) ///  /* White borders for states */
    legend(label(1 "Illegal") /// 
           label(2 "Legal") /// 
           label(3 "Legal for Credit Unions"))

* Generate the map with corrected colors and legend
spmap legal_pls using "..\data\maps\state_coord.dta", ///
	id(id_state) ///
    clmethod(unique) ///
	clnumber(2) ///
	ndfcolor(black) ///
	ndocolor(white) ///
	ndsize(medthin) ///
    fcolor(brown*1.5 blue) ///  /* Black = Illegal, Brown = Legal, Blue = Legal for Credit Unions */
    ocolor(white white) ///  /* White borders for states */
	osize(medthin medthin) ///
    legend (label(1 "Illegal") size(large)) /// 
    legend (label(2 "Legal")) /// 
    legend (label(3 "Legal for Credit Unions"))
	
graph export "..\output\plsStateLegality.pdf", as(pdf) width(10) replace
