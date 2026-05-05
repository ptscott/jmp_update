* ptscott
* some descriptive tables and figures 

clear all
version 17
set more off

capture noisily do "project_paths.do"
if _rc {
    do "code_final/project_paths.do"
}
local dbfolder        "${LUC_ROOT}"
local codefolder      "${LUC_CODE_FINAL}"

local rentsfolder     "${LUC_RAW}rents/"
local cpifile         "${LUC_RAW}cpi.csv"
local costsfolder     "${LUC_RAW}costs_ers/"
local gpfile          "${LUC_RAW}gov_programs.csv"
local countyfile      "${LUC_RAW}county_info.dta"
local regionfile      "${LUC_RAW}ers_regions.dta"
local countyloc       "${LUC_RAW}county_locations.dta"

local datafolder      "${LUC_DATA}"
local readyfolder     "${LUC_READY}"
local finishedfolder  "${LUC_FINISHED}"
local resultsfolder   "${LUC_RESULTS}"

local stlist =   "al ar ca co ga id il in ia ks ky la md mi mn ms mo mt ne nj ny nc nd oh ok or pa sc sd tn tx ut wa wi wy"
local fipslist = "1  5  6  8  13 16 17 18 19 20 21 22 24 26 27 28 29 30 31 34 36 37 38 39 40 41 42 45 46 47 48 49 53 55 56"



*------------------------------------------------------------------------------------------------------------
* graphs comparing expected yields to actual yields
* let's focus on the years used for estimation in the main specification: 2008-2021


use "`datafolder'processed/yields.dta", clear
destring yield, replace ignore(",")

do yield_conversions.do


* number of non-zero non-missing observations in years of interest
gen plotyears = 1 if year >= 2008 & year <= 2021 & yield != 0 & yield!=.
bysort fips cropindex: egen nplotyears = total(plotyears)

* number of good observations for purposes of yield regressions (see yield regressions.do)
* minimum 5 good obs to be in the yield regressions and have a county-crop fixed effect
merge m:1 fips cropindex using "`datafolder'processed/county_data/good_obs.dta"
rename _merge merge_goodobs

merge 1:1 fips cropindex year using "`readyfolder'expected_yields.dta"

keep if year >= 2008 & year <= 2021
drop if yield==0 | yield==.

collapse (mean) yield yhat good_obs nplotyears _merge merge_goodobs, by(fips cropindex)

replace good_obs=0 if good_obs==.

local conditions = "harvested!=0 & harvested !=."
local mstyle1 = "mcolor(gray)"
local mstyle2 = "mfcolor(white) mcolor(black)"
local commonoptions = `"ytitle("actual yield") nodraw bgcolor(white) graphregion(color(white)) legend( order(1 "in fixed effects regression" 2 "predictions based on neighbors") rows(2))"'

label variable yield "actual yield"
label variable yhat  "average predicted yield, 2008-2021"

***********************
* FEED CROPS

scatter yield yhat if cropindex==11 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==11 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==11, lc(black) name(panela, replace)  ///
	ylabel(0(2)6.5) xlabel(0(2)6.5) title("corn") `commonoptions'

scatter yield yhat if cropindex==12 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==12 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==12, lc(black) name(panelb, replace)  ///
	ylabel(0(1)3) xlabel(0(1)3) title("sorghum") `commonoptions'

scatter yield yhat if cropindex==21 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==21 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==21, lc(black) name(panelc, replace)  ///
	ylabel(0(.6)2) xlabel(0(.6)2) title("soybeans") `commonoptions'

grc1leg panela panelb panelc, cols(2) legendfrom(panela) graphregion(color(white))
graph export "`resultsfolder'yields_corn_etc.eps", replace



***********************
* SMALL GRAINS

scatter yield yhat if cropindex==31 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==31 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==31, lc(black) name(panela, replace)  ///
	ylabel(0(1)3) xlabel(0(1)3) title("winter wheat") `commonoptions'


scatter yield yhat if cropindex==32 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==32 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==32, lc(black) name(panelb, replace)  ///
	ylabel(0(1)3) xlabel(0(1)3) title("durum wheat") `commonoptions'   


scatter yield yhat if cropindex==33 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==33 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==33, lc(black) name(panelc, replace)  ///
	ylabel(0(1)3) xlabel(0(1)3) title("other wheat") `commonoptions'    

scatter yield yhat if cropindex==34 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==34 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==34, lc(black) name(paneld, replace)  ///
	ylabel(0(1)3) xlabel(0(1)3) title("barley") `commonoptions'    

grc1leg panela panelb panelc paneld, cols(2) legendfrom(panela) graphregion(color(white))

graph export "`resultsfolder'yields_small_grains.eps", replace    


***********************
* COTTON, etc

scatter yield yhat if cropindex==41 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==41 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==41, lc(black) name(panela, replace)  ///
	ylabel(2(1)4) xlabel(2(1)4) title("rice") `commonoptions'

scatter yield yhat if cropindex==35 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==35 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==35, lc(black) name(panelb, replace)  ///
	ylabel(0(.5)2) xlabel(0(.5)2) title("oats") `commonoptions'    

scatter yield yhat if cropindex==51 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==51 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==51, lc(black) name(panelc, replace)  ///
	ylabel(0(.25)1) xlabel(0(.25)1) title("upland cotton") `commonoptions'    

scatter yield yhat if cropindex==52 & good_obs>=5 & nplotyears >=2, `mstyle1'  ///
	|| scatter yield yhat if cropindex==52 & good_obs<5 & nplotyears >=2, `mstyle2'  ///
	|| line yhat yhat if cropindex==52, lc(black) name(paneld, replace)  ///
	ylabel(0(.25)1) xlabel(0(.25)1) title("pima cotton") `commonoptions'    

grc1leg panela panelb panelc paneld, cols(2) legendfrom(panela) graphregion(color(white))

graph export "`resultsfolder'yields_cotton.eps", replace

