* sampole_agreement.do
* ptscott, Jan 2024
* construct caloric yields and price indices


clear all
version 17
set more off

capture noisily do "project_paths.do"
if _rc {
    do "code_final/project_paths.do"
}
local dbfolder        "${LUC_ROOT}"
local codefolder      "${LUC_CODE_FINAL}"

local futuresfolder   "${LUC_RAW}futures/"
local commfolder      "${LUC_RAW}spot/"
local rentsfolder     "${LUC_RAW}rents/"
local cpifile         "${LUC_RAW}cpi.csv"
local costsfolder     "${LUC_RAW}costs_ers/"
local gpfile          "${LUC_RAW}gov_programs.csv"
local countyfile      "${LUC_RAW}county_info.dta"
local regionfile      "${LUC_RAW}ers_regions.dta"
local countyloc       "${LUC_RAW}county_locations.dta"
local preceived       "${LUC_PROCESSED}preceived.dta"

local datafolder      "${LUC_DATA}"
local readyfolder     "${LUC_READY}"
local finishedfolder  "${LUC_FINISHED}"
local resultsfolder   "${LUC_RESULTS}"

local stlist =   "al ar ca co ga id il in ia ks ky la md mi mn ms mo mt ne nj ny nc nd oh ok or pa sc sd tn tx ut wa wi wy"
local fipslist = "1  5  6  8  13 16 17 18 19 20 21 22 24 26 27 28 29 30 31 34 36 37 38 39 40 41 42 45 46 47 48 49 53 55 56"


*------------------------------------------------------------------------------------------------------------
* price indices for sample counties by year

forvalues b = 1/7 {
  use "`readyfolder'expected_returns_interim.b`b'.dta", clear

  keep fips year cropindex yhat ep avshare st_wt
  gen lep = log(ep)
  collapse (mean) lep [aweight = st_wt], by(fips year)
  gen ep_index = exp(lep)
  save "`finishedfolder'price_index.b`b'.dta", replace

  gen keeper = 0
  gen stindex = .
  local i = 1

  foreach st in `fipslist' {
  	merge m:1 fips using "`readyfolder'sample_counties_`st'.dta"
  	replace keeper = 1 if _merge==3
  	replace stindex = `i' if _merge==3
  	drop _merge
  	local i = `i'+1
  }

  keep if keeper==1
  keep stindex fips year ep_index
  sort stindex fips year
  order stindex fips year
  save "`finishedfolder'price_index.b`b'.dta", replace

  foreach st in `fipslist' {
  	use "`finishedfolder'price_index.b`b'.dta", clear
  	merge m:1 fips using "`readyfolder'sample_counties_`st'.dta"
  	keep if _merge==3
  	drop _merge
  	outsheet using "`finishedfolder'price_index_`st'.b`b'.csv", names comma replace
  }
}

* ---------------------------------------------------------------------------------------------------
* average caloric yield by county, using 2011 expected yields

forvalues b = 1/7 {
use "`readyfolder'expected_returns_interim.b`b'.dta", clear

keep fips year cropindex yhat avshare st_wt

gen calories = 94640 if cropindex==11
replace calories = 82208 if cropindex==12
replace calories = 95400 if cropindex==21
replace calories = 96900 if cropindex>=31 &  cropindex<=33
replace calories = 55536 if cropindex==34
replace calories = 57440 if cropindex==35
replace calories = 1590 if cropindex==41
replace calories = 0 if cropindex==51
replace calories = 0 if cropindex==52

gen yield_kcal = yhat*calories
collapse (mean) yield_kcal [aweight = st_wt], by(fips year)
keep if year==2011

gen keeper = 0
gen stindex = .
local i = 1

save "`finishedfolder'caloric_yields_all.b`b'.dta", replace

foreach st in `fipslist' {
  merge m:1 fips  using "`readyfolder'sample_counties_`st'.dta"
  replace keeper = 1 if _merge==3
  replace stindex = `i' if _merge==3
  drop _merge
  local i = `i'+1
}

keep if keeper==1
keep stindex fips year yield_kcal
sort stindex fips year
order stindex fips year

save "`finishedfolder'caloric_yields.b`b'.dta", replace

foreach st in `fipslist' {
	use "`finishedfolder'caloric_yields.b`b'.dta", clear
	merge m:1 fips using "`readyfolder'sample_counties_`st'.dta"
	keep if _merge==3
	drop _merge
	outsheet using "`finishedfolder'caloric_yields_`st'.b`b'.csv", names comma replace
}
}


* ---------------------------------------------------------------------------------------------------
*  make a csv file with all the locations

use "`datafolder'processed/county_coordinates.dta", clear
gen keeper = 0
foreach st in `fipslist' {
  merge 1:m fips using "`readyfolder'sample_counties_`st'.dta"
  replace keeper = 1 if _merge==3
  drop _merge
}
keep if keeper==1
drop keeper
format lat %12.6f
format lon %12.6f
outsheet using "`finishedfolder'county_coordinates.csv", comma names replace
