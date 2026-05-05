* ptscott, August 2023
* prepare CDL data for analysis as choice data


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
* prepare raw multinomial data

foreach st in `fipslist' {
    display "`st'"
    insheet using "`datafolder'spatial/`st'.csv", clear

    * there are typically a few points at the borders classified as being in neighboring states
    keep if fipsstate==`st'
    gen fips = fipsstate*1000 + fipscounty
    forvalues y = 2006/${LUC_ANALYSIS_END_YEAR} {
      capture rename cdl`y' z`y'
      destring z`y', ignore("NA") replace
      gen missing = (z`y'==.)
      su missing
      if (`r(mean)' > .1) {
          drop z`y'
          display "for `st', `y' has too many missing values"
      }
      drop missing

    }
    do "`codefolder'classifyCropscape.do"

    keep if gap_sts=="NA"


    * drop if a field is categorized as water or developed land in ANY year
    forvalues yr=2006/${LUC_ANALYSIS_END_YEAR} {
        capture drop if z`yr' == .
        capture drop if j`yr' == 8
        capture drop if j`yr' == .
    }

    order j*, alphabetic

    sort fips
    drop id
    gen id = _n
    save "`datafolder'processed/choice_data/`st'_multinomial.dta", replace

}

*------------------------------------------------------------------------------------------------------------
* multinomial choice data
* although not used in regressions, this will be used to define sample counties

foreach st in `fipslist' {
  display "`st'"
	local finished_data "`datafolder'processed/choice_data/finished_data_`st'.csv"
	local choice_data   "`datafolder'processed/choice_data/`st'_multinomial.dta"

	use "`choice_data'", clear

    destring slope, force replace
    drop if slope==.
    gen zcat = slope*100
    replace zcat = round(zcat)

	keep fips j* zcat
	contract fips j* zcat
	rename _freq nfield

	gen fid = _n
	reshape long j, i(fid zcat) j(year)

	order fid nfield fips year j zcat
	sort  fips fid year

	outsheet using "`finished_data'", names comma replace
}



*------------------------------------------------------------------------------------------------------------
* omit any counties with missing returns,
* negligible share of land in crops, or too high a proportion of "other crops"

foreach st in `fipslist' {
  display "`st'"
  insheet using "`datafolder'processed/choice_data/finished_data_`st'.csv", names comma clear
  forvalues j=1/7 {
    gen d`j' = (j==`j')
	gen s`j' = (j==`j')
  }
  collapse (mean) s* (sum) d* [fweight=nfield], by(fips year)

  merge 1:1 fips year using "`readyfolder'expected_returns.b1.dta"
  keep if _merge==3

  * total observations in crops I model returns for
  gen td = d1 + d2 + d3 + d4 + d5

  * exclude a county from analysis if there is ever less than 10 observations
  * in crops in a year in the crops that I model returns for
  gen flag = 1 if td < 10

  * exclude a county if the share of cropland in crops that I model returns for
  * is ever less than 15%
  * this used to be 20%; relaxing it a little with the longer panel
  replace flag = 1 if d6/(d6+td) > .85

  replace flag =0 if flag==.
  bysort fips: egen cflag = max(flag)

  drop if cflag==1
  contract fips
  keep fips
  sort fips
  save "`readyfolder'sample_counties_`st'.dta", replace
}

*------------------------------------------------------------------------------------------------------------
* select returns data only for sample counties

forvalues b = 1/7 {
foreach st in `fipslist' {
  use "`readyfolder'expected_returns.b`b'.dta", clear
  merge m:1 fips  using "`readyfolder'sample_counties_`st'.dta"
  keep if _merge==3
  drop _merge
  sort fips year
  outsheet using "`finishedfolder'returns_bin_`st'.b`b'.csv", names comma replace
}
}
