* smoothing_weights.do
* ptscott, June 2016
* makes weights between counties based on distances based on lat/lon
* for use in smoothing CCP estimation

clear all
version 17
set more off

* create weights for smoothing estimates across counties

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


foreach st in `fipslist' {
	*display "`st'"
	* create smoothing weights
	use "`datafolder'processed/county_coordinates.dta", clear
	drop if lon == .

	* get only sample counties for relevant state
	merge 1:m fips using "`readyfolder'sample_counties_`st'.dta"
	keep if _merge==3
	drop _merge

	run "`codefolder'make_smoothing_weights.do"
	drop countyindex
	order fips lat lon
	sort fips lat lon w*
	outsheet fips lat lon w* using "`finishedfolder'smoothing_weights_bin_`st'.csv", names comma replace
}
