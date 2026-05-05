* ptscott, Feb 2017
* output panel choice data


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
* convert choice data to binary model format,
* create field states
* select sample counties

forvalues c = 0/3 {
forvalues f = 1/2 {
foreach st in `fipslist' {

	insheet using "`datafolder'processed/choice_data/finished_data_`st'.csv", names comma clear
	replace j = 1 if j<=6
	replace j = 2 if j==7

	su year
	local t1 = r(min)

	xtset fid year

	gen k = .
	* finite reversion model
	if `f'==1 {
		replace k = 0 if L.j==1 & year>= `t1' + `c'
		if `c' == 0 {
			replace k = 0 if year>= `t1' + `c'
		}
		if `c' == 1 {
			replace k = 1 if L.j==2 & year >= `t1' + `c'
		}
		if `c' == 2 {
			replace k = 1 if L.j==2 & L2.j==1 & year >= `t1' + `c'
			replace k = 2 if L.j==2 & L2.j==2 & year >= `t1' + `c'
		}
		if `c' == 3 {
			replace k = 1 if L.j==2 & L2.j==1 & year >= `t1' + `c'
			replace k = 2 if L.j==2 & L2.j==2 & L3.j==1 & year >= `t1' + `c'
			replace k = 3 if L.j==2 & L2.j==2 & L3.j==2 & year >= `t1' + `c'
		}
	}
	* renewal sequence model
	if `f'==2 {
		if `c' == 0 {
			replace k = 0 if year>= `t1' + `c'
		}
		if `c' == 1 {
			replace k = 0 if L.j==2 & year>= `t1' + `c'
			replace k = -1 if L.j==1 & year>= `t1' + `c'
		}
		if `c' == 2 {
			replace k = 0 if L.j==2 & L2.j==1 & year>= `t1' + `c'
			replace k = -1 if L.j==1 & L2.j==2 & year>= `t1' + `c'
			replace k = -2 if L.j==1 & L2.j==1 & year>= `t1' + `c'
			replace k = 1 if L.j==2 & L2.j==2 & year>= `t1' + `c'
		}
		if `c' == 3 {
			replace k = 0 if L.j==2 & L2.j==1 & year>= `t1' + `c'
			replace k = -1 if L.j==1 & L2.j==2 & year>= `t1' + `c'
			replace k = -2 if L.j==1 & L2.j==1 & L3.j==2 & year>= `t1' + `c'
			replace k = -3 if L.j==1 & L2.j==1 & L3.j==1 & year>= `t1' + `c'
			replace k = 1 if L.j==2 & L2.j==2 & L3.j==1 & year>= `t1' + `c'
			replace k = 2 if L.j==2 & L2.j==2 & L3.j==2 & year>= `t1' + `c'
		}
	}

	* we want to re-contract by choice sequence
	reshape wide j k, i(fid) j(year)

	* make sure to re-sum the number of fields
	bysort fips j* k*: egen tfield = total(nfield)
	contract fips j* k* tfield zcat
	drop _freq
	rename tfield nfield

	sort fips
	gen fid = _n
	reshape long j k, i(fid) j(year)
	keep fid nfield fips year k j zcat
	order fid nfield fips year k j

	* keep only sample counties
	merge m:1 fips using "`readyfolder'sample_counties_`st'.dta"
	keep if _merge==3

	* keep only choice data from 2008 onwards -- 2007 CCP's are always going to depend
	* on data from 2006 and earlier, which doesn't look so great
	* also, we don't have rents for some states in 2007
	keep if year>=2008

	keep  fid nfield fips year k j zcat
	order fid nfield fips year k j zcat
	sort fips fid year
	outsheet using "`finishedfolder'binary_data_`st'.c`c'.f`f'.csv" if k!=., names comma replace

}
}
}
