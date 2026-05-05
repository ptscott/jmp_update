* ptscott
* create expected returns measure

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
local costsfolder     "${LUC_COSTS_ERS}"
capture confirm file "`costsfolder'CornCostReturn.xlsx"
if _rc {
    local costsfolder "${LUC_COSTS_ERS_LEGACY}"
}
local gpfile          "${LUC_RAW}gov_programs.csv"
local countyfile      "${LUC_RAW}county_info.dta"
local regionfile      "${LUC_RAW}ers_regions.dta"
local countyloc       "${LUC_RAW}county_locations.dta"

local datafolder      "${LUC_DATA}"
local readyfolder     "${LUC_READY}"
local finishedfolder  "${LUC_FINISHED}"

local stlist =   "al ar ca co ga id il in ia ks ky la md mi mn ms mo mt ne nj ny nc nd oh ok or pa sc sd tn tx ut wa wi wy"
local fipslist = "1  5  6  8  13 16 17 18 19 20 21 22 24 26 27 28 29 30 31 34 36 37 38 39 40 41 42 45 46 47 48 49 53 55 56"




* versions of expected returns:
* b1 - per-acre cost proportional to expected yield, uses public spot forecasts from planting season
* b2 - fixed per-acre cost within each region and crop, uses public spot forecasts from planting season
* b3 - per-acre cost proportional to expected yield, uses public spot forecasts from previous fall regardless of planting season
* b4 - fixed per-acre cost within each region and crop, uses public spot forecasts from previous fall regardless of planting season
* b5 - per-acre cost proportional to expected yield, uses public spot forecasts from dec for spring planting
* b6 - fixed per-acre cost within each region and crop, uses public spot forecasts from dec for spring planting
* b7 - like b1 but ignore pasture (non-crop) returns



*------------------------------------------------------------------------------------------------------------
* get cost data ready
* these costs came from ERS's costs and returns reports
* the data are in dollars per acre


clear
gen cost = .
save temp, replace

foreach comm in Barley Corn Cotton Oats Rice Sorghum Soybeans Wheat {
	import excel using "`costsfolder'`comm'CostReturn.xlsx", sheet("Data sheet (machine readable)") firstrow clear
	keep if Item == "Total, operating costs"
	keep Year Value Region
	rename Year year
	rename Value cost
	rename Region regionname
	gen cropname = "`comm'"
	append using temp
	save temp, replace
}

gen region = .

replace region = 0 if regionname=="U.S. total"
replace region = 1 if regionname=="Heartland"
replace region = 2 if regionname=="Northern Crescent"
replace region = 3 if regionname=="Northern Great Plains"
replace region = 4 if regionname=="Prairie Gateway"
replace region = 5 if regionname=="Eastern Uplands"
replace region = 6 if regionname=="Southern Seaboard"
replace region = 7 if regionname=="Fruitful Rim"
replace region = 8 if regionname=="Basin and Range"
replace region = 9 if regionname=="Mississippi Portal"

* note that for Rice, ERS uses different definitions of regions. We assign the most similar standard regional code
replace region = 9 if regionname=="Mississippi River Delta"
replace region = 7 if regionname=="California"

drop if region==.



gen cropindex = .
replace cropindex = 11 if cropname=="Corn"
replace cropindex = 12 if cropname=="Sorghum"
replace cropindex = 21 if cropname=="Soybeans"
replace cropindex = 30 if cropname=="Wheat"
replace cropindex = 34 if cropname=="Barley"
replace cropindex = 35 if cropname=="Oats"
replace cropindex = 41 if cropname=="Rice"
replace cropindex = 50 if cropname=="Cotton"

gen crop = lower(cropname)
drop cropname

order cropindex region year crop regionname cost


* deflate
merge m:1 year using "`readyfolder'cpi.dta"
keep if _merge==3
drop _merge
replace cost = cost/cpi
drop cpi

* convert to per-hectare
replace cost = cost*2.47105


* for crop-regions where data is incomplete, drop
* later, we will fill in missing regional cost information with
* national cost information
* we drop stuff now  to prevent switching from using regional
* cost information to national mid-sample, which would create
* potentially spurious variation
* this mostly affects sorghum, and also small grains in a few cases

local required_cost_year = ${LUC_COST_END_YEAR}
quietly summarize year if cost!=.
if r(max) < `required_cost_year' {
    local required_cost_year = r(max)
}
bysort cropindex region: egen maxyear = max(year)
drop if maxyear<`required_cost_year'
drop maxyear

save "`readyfolder'costs.dta", replace

*------------------------------------------------------------------------------------------------------------
* get gov't programs data ready
* these data include target prices and direct payments
* rice is per cwt
* cotton is per lb
* others are per bu
* these are from the Price Loss Coverage program
* (https://www.fsa.usda.gov/programs-and-services/arcplc_program/arcplc-program-data/index)
* PLC payments 85% of the difference between the price and effective reference price
* these data are effective reference prices since 2019
* previously, they were just called "reference prices"

insheet using "`gpfile'", clear comma names
reshape long c, i(var year) j(cropindex)
rename c tp

* convert to $/tonne
replace tp = tp/56*2.204623*1000 if cropindex==11 
replace tp = tp/56*2.204623*1000 if cropindex==12 
replace tp = tp/60*2.204623*1000 if cropindex==21 
replace tp = tp/60*2.204623*1000 if cropindex==30 
replace tp = tp/48*2.204623*1000 if cropindex==34 
replace tp = tp/32*2.204623*1000 if cropindex==35 
replace tp = tp/100*2.204623*1000 if cropindex==41 
replace tp = tp*2.204623*1000 if cropindex==51

* deflate
merge m:1 year using "`readyfolder'cpi.dta"
keep if _merge==3
drop _merge
replace tp = tp/cpi
drop cpi

sort year cropindex
save "`readyfolder'gov_programs.dta", replace


*------------------------------------------------------------------------------------------------------------

* arrange raw data (expected price, expected yield, costs) by county and year
foreach season in spring fall dec {
	use "`readyfolder'expected_yields.dta", clear
	gen stfips = floor(fips/1000)

    merge m:1 stfips year cropindex using "`datafolder'returns/expected_prices_`season'.dta"


	* we will use US-wide price averages when state prices aren't available
	drop if _merge==2 & state!="United States"

	gen usep = ep if state=="United States"
	bysort year cropindex: egen usep_fill = mean(usep)
	replace ep = usep_fill if ep==.

	gen usfep = fep if state=="United States"
	bysort year cropindex: egen usfep_fill = mean(usfep)
	replace fep = usfep_fill if fep==.
	drop _merge usfep usfep_fill

	* drop country-level observations
	drop if fips==.

	* get average share and acreage of land in each crop
	merge m:1 fips cropindex using "`readyfolder'average_shares.dta"
	drop if _merge==2
	keep fips year cropindex yhat ep fep avshare harvested
	order fips year cropindex yhat ep fep avshare harvested

	* get region codes
	merge m:1 fips using "`regionfile'"
	keep if _merge==3
	drop _merge

	* bring in gov't payment info
	gen cropindex_backup = cropindex
	replace cropindex = 30 if cropindex == 31 | cropindex == 32 | cropindex == 33
	merge m:1 cropindex year using  "`readyfolder'gov_programs.dta"


	* we don't have govt programs data for 1997 -- shouldn't matter but let's drop 97
	* only observations without merge should be 1997 and pima cotton
	count if _merge!=3 & year>=1998 & cropindex!=52
	drop if year==1997
	tab cropindex if _merge==1
	drop _merge

	* get costs
	* only have one type of wheat and cotton costs: match them will all subcrops
	replace cropindex = 50 if cropindex == 51 | cropindex == 52
	merge m:1 cropindex region year using "`readyfolder'costs.dta"
	drop _merge


	* restore cropindex variable
	replace cropindex = cropindex_backup


	* note: decent number of counties with positive acreage of a crop, but without regional reports
	* on the costs for that crop
	tab cropindex region if avshare>0 & avshare!=. & cost==.

	* drop the all-USA observations
	drop if fips==.

	* merge in county-level planting season
	merge m:1 fips using "`datafolder'processed/planting_seasons.dta"
	drop _merge

	* get counties which have  appropriate season
	save "`datafolder'returns/returns_data_raw_`season'_all.dta", replace
}


* ---------------------------------------
* import pasture rent data



insheet using "`rentsfolder'pasture_counties.csv", names comma clear
rename countyansi cfips
rename stateansi stfips
rename rentcashpasturelandexpensemeasur pasturerent
drop if cfips==.
gen fips = stfips*1000+cfips
keep year stfips fips pasturerent
save "`datafolder'countyrents.dta", replace

insheet using "`rentsfolder'pasture_states.csv", names comma clear
rename stateansi stfips
rename value pasturerent_st
keep year stfips pasturerent_st
destring pasturerent, ignore("(S)") replace

* lots of missing observations for 2015 and 2018
* impute them based on average growth rates
reshape wide pasturerent_st, i(stfips) j(year)
reshape long pasturerent_st, i(stfips) j(year)
sort stfips year


gen growth = pasturerent_st[_n]/pasturerent_st[_n-1] if year==2015
egen avgrowth = mean(growth)
replace pasturerent_st = pasturerent_st[_n-1]*avgrowth if year==2015 & pasturerent_st==.
drop growth avgrowth

gen growth = pasturerent_st[_n]/pasturerent_st[_n-1] if year==2018
egen avgrowth = mean(growth)
replace pasturerent_st = pasturerent_st[_n-1]*avgrowth if year==2018 & pasturerent_st==.
drop growth avgrowth

* also fill in 2007-6 similarly
* look at growth rates to 2008 for non-missing, use those growth rates to backward
* project missing values
gen growth = pasturerent_st[_n]/pasturerent_st[_n+2] if year==2006
egen avgrowth = mean(growth)
replace pasturerent_st = pasturerent_st[_n+2]*avgrowth if year==2006 & pasturerent_st==.
drop growth avgrowth

gen growth = pasturerent_st[_n]/pasturerent_st[_n+1] if year==2007
egen avgrowth = mean(growth)
replace pasturerent_st = pasturerent_st[_n+1]*avgrowth if year==2007 & pasturerent_st==.
drop growth avgrowth


* note we have some missing observations, but all of these are for
* states that we will eventually drop
tab stfips if pasturerent_st==. & year>=2008


save "`datafolder'staterents.dta", replace


* replace missing county rents with state rents
use "`readyfolder'data_template.dta", clear
contract fips year
drop _freq
gen stfips = floor(fips/1000)
merge 1:1 fips year using "`datafolder'countyrents.dta"
drop if _merge==2
drop _merge

* of concern: NJ is only state missing pasture rents in the final regressions
* impute NJ pasture rents based on NY
gen stfips_backup = stfips
replace stfips = 36 if stfips==34

merge m:1 stfips year using "`datafolder'staterents.dta", update
drop if _merge==2
drop _merge

drop stfips
rename stfips_backup stfips


* deflate
merge m:1 year using "`readyfolder'cpi.dta"
keep if _merge==3
drop _merge
replace pasturerent = pasturerent/cpi
replace pasturerent_st = pasturerent_st/cpi

* fill in values using state-level rents when missing
* for counties with some non-missing observations, adjust
* using typical ratio to state rent

rename pasturerent pasturerent_co


bysort fips: egen rent_ratio = mean(pasturerent_co/pasturerent_st)

gen pasturerent = pasturerent_co
replace pasturerent = pasturerent_st*rent_ratio if pasturerent==.

* for counties with no rent data, just use state rent
replace pasturerent = pasturerent_st if pasturerent==.


bysort year: count if pasturerent==.
bysort year: count if pasturerent==0
tab stfips if pasturerent==. & year>=2008

* convert to per hectare
replace pasturerent_co = pasturerent_co*2.47105
replace pasturerent_st = pasturerent_st*2.47105
replace pasturerent = pasturerent*2.47105


drop cpi stfips
sort fips year
save "`readyfolder'pasture_rent.dta", replace

*------------------------------------------------------------------------------------------------------------
* fall-price based expected prices for fall planting counties
use "`datafolder'returns/returns_data_raw_fall_all.dta", clear
keep if winter_county==1
save "`datafolder'returns/returns_data_raw_fall_only.dta", replace

*------------------------------------------------------------------------------------------------------------

forvalues i = 1/6 {
	* expected prices are based on different timing for spring planting counties
	if (`i'==1 | `i'==2) {
		use "`datafolder'returns/returns_data_raw_spring_all.dta", clear
	}
	else if (`i'==3 | `i'==4) {
		use "`datafolder'returns/returns_data_raw_fall_all.dta", clear
	}
	else if (`i'==5 | `i'==6) {
		use "`datafolder'returns/returns_data_raw_dec_all.dta", clear
	}

	* always based expected prices on fall prices for fall-planting counties
	keep if winter_county==0
	append using "`datafolder'returns/returns_data_raw_fall_only.dta"

	* effective price is higher between target price and expected market price
	* but farmers only get it on 85% of their acres, so it's like USDA
	* only makes up 85% of the difference between the two
	* also, only do this through 2014 because 2014 Farm Bill decoupled
	* counter-cyclical payments from current production
	rename ep mp
	rename fep fmp
	replace tp = 0 if tp==.

	gen ep = mp
	replace ep = mp + .85*(tp-mp) if tp>mp & year<=2014

	gen fep = fmp
	replace fep = fmp + .85*(tp-fmp) if tp>fmp & year<=2014

	bysort cropindex_backup: su ep fep mp fmp tp
	bysort cropindex_backup: su ep fep mp fmp tp if year>=2007
	gen targeted = (ep==tp & mp!=.)
	bysort cropindex_backup: su targeted if year>=2008 & mp!=.
	drop targeted

	* in figuring unit costs, make sure we only use observations
	* where we observe both yields and costs
	replace harvested = . if cost==. | yhat==.

	* costs proportional to yields
	if (`i'==1 | `i'==3 | `i'==5) {
		rename cost avcost

		bysort region cropindex year: egen tc_region = total(avcost*harvested)
		bysort region cropindex year: egen tq_region = total(yhat*harvested)
		gen unitcost = tc_region/tq_region
		replace unitcost = . if unitcost == 0

		* for crop-regions missing cost information, use national unit costs
		* bysort cropindex year: egen tc_all = total(avcost*harvested)
		* bysort cropindex year: egen tq_all = total(yhat*harvested)
		* replace unitcost = tc_all/tq_all if unitcost==.
		* replace unitcost = . if unitcost == 0

		* expected returns with cost proportional to yield
		gen r = yhat*(ep - unitcost)

		* next year's expected returns based on this year's info
		gen fr = yhat*(fep - unitcost)
	}
	* fixed cost per acre for each ERS region-crop
	else if (`i'==2 | `i'==4 | `i'==6) {
		bysort cropindex year: egen tc_all = total(cost*harvested)
		bysort cropindex year: egen tq_all = total(yhat*harvested)
		gen unitcost = tc_all/tq_all

		* average yield by region
		bysort region cropindex year: egen tq_region = total(yhat*harvested)
		bysort region cropindex year: egen ta_region = total(harvested)
		gen ymean_region = tq_region/ta_region

		replace cost = unitcost*ymean_region if cost==.

		* expected returns with fixed cost per acre
		gen r = yhat*ep - cost

		* next year's expected returns based on this year's info
		gen fr = yhat*fep - cost
	}

	drop cropindex
	rename cropindex_backup cropindex
	bysort cropindex: su r

	gen stfips = floor(fips/1000)

	gen nonmissing = (r!=.)
	bysort stfips year cropindex: egen st_ac = total(nonmissing*harvested)
	bysort stfips year: egen st_tac = total(nonmissing*harvested)
	gen st_wt = st_ac/st_tac

	replace r = . if st_wt ==0
	replace fr = . if st_wt ==0

	* keep track of which crops a county has returns info for
	* specifically, the sum of the total state weights for the crops that county has returns info for
	replace st_wt = 0 if r==0 | r==.
	bysort fips year: egen twt = total(st_wt)

	save "`readyfolder'expected_returns_interim.b`i'.dta", replace

}


* ---------------------------------------
* save version of returns without subtracting pasture rents for robustness checks

use "`readyfolder'expected_returns_interim.b1.dta", clear
save "`readyfolder'expected_returns_interim.b7.dta", replace
collapse (mean) r fr twt [aweight=st_wt], by(fips year)

* flag a county-year if the returns info is based on crops which are not representative for that county
gen flag = (twt<.7)  & year>=2008
bysort fips: egen nbad = total(flag)
* note: if a county has the flag in one year, it has them in all years
tab nbad
drop if nbad>0
* end up dropping 1428 and keeping 15450 county-years for b1 version

keep fips year r fr
order fips year r fr
save "`readyfolder'expected_returns.b7.dta", replace



* notes after inspecting interim returns data:
* - generally levels look good relative to ERS costs & returns reports,
* - changes over time generally look in line with price changes
* - the only crop whose levels I don't like is 32, durum wheat, 
*   which has too much cross-sectional heterogeneity and a relatively high rate of negative returns
* - also, pima cotton returns are  high relative to other crops, but it's pretty rare

* ---------------------------------------
* subtract pasture rents from cropland rents

forvalues i = 1/6 {
	use "`readyfolder'expected_returns_interim.b`i'.dta", clear
	collapse (mean) r fr twt [aweight=st_wt], by(fips year)

	merge 1:1 fips year using "`readyfolder'pasture_rent.dta"
	keep if _merge==3
	drop _merge
	replace r = r - pasturerent

	* flag a county-year if the returns info is based on crops which are not representative for that county
	* sometimes there are misleadingly low weights in 1997
	gen flag = (twt<.7) & year!=1997
	bysort fips: egen nbad = total(flag)
	* note: if a county has the flag in one year, it has them in all years
	tab nbad
	drop if nbad>0

	keep fips year r fr
	order fips year r fr
	save "`readyfolder'expected_returns.b`i'.dta", replace
	outsheet using "`readyfolder'expected_returns.b`i'.csv", comma replace
}


* make sure the sample is the same for the no-rents version
use "`readyfolder'expected_returns.b7.dta", clear
merge 1:1 fips year using "`readyfolder'expected_returns.b1.dta"
drop if _merge==1
drop _merge
save "`readyfolder'expected_returns.b7.dta", replace
outsheet using "`readyfolder'expected_returns.b7.csv", comma replace

* ---------------------------------------
* make sure sample is consistent across b

use "`readyfolder'expected_returns.b1.dta", clear
forvalues b = 2/7 {
	merge 1:1 fips year using "`readyfolder'expected_returns.b`b'.dta"
	drop _merge
}
