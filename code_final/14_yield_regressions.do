* ptscott, August 2023
* calculates expected yields for each sample point,
* by averaging over historical weather outcomes

* ptscott
* some descriptive tables and figures 

clear all
version 17
set more off
set maxvar 10000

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

local croplist = "11 12 21 31 32 33 34 35 41 51 52"

* minimum number of periods with non-trivial acreage for a county-crop fixed effect to be taken seriously
local mingood = 5

*------------------------------------------------------------------------------------------------------------

insheet using "`datafolder'processed/planting_seasons.csv", clear
save "`datafolder'processed/planting_seasons.dta", replace

*------------------------------------------------------------------------------------------------------------
* make file with state dummies

use "`regionfile'", clear
gen stfips = floor(fips/1000)
contract stfips
gen stindex = _n

* make dummies
tab stindex, gen(dst)

keep stfips stindex dst*
sort stindex
save "`datafolder'processed/state_dummies.dta", replace

*------------------------------------------------------------------------------------------------------------
* prep raw yields data

clear
gen stfips = .
save temp, replace

* assemble weather data 
foreach st in `fipslist' {
  insheet using "`datafolder'processed/weather/`st'.csv", clear
  append using temp
  save temp, replace
}

keep if season=="summer"
save temp, replace

* merge in weather data

use "`datafolder'processed/yields.dta", clear
merge m:1 fips year using temp
keep if _merge==3
drop _merge


* merge in planting season variable
merge m:1 fips using "`datafolder'processed/planting_seasons.dta"
keep if _merge==3
drop _merge

* transform yields to appropriate units (tonnes/ha)
destring yield, ignore(",") replace

do "`codefolder'yield_conversions.do"


save yields_temp, replace

*------------------------------------------------------------------------------------------------------------
* reference data set with average harvest area for each crop by county (no missing lines)


use "`datafolder'processed/area.dta", clear

destring planted harvested, ignore(",") replace

replace harvested=0 if harvested==.
collapse (mean) harvested, by(fips cropindex)
save temp, replace

* list of counties
use "`regionfile'", clear
* get total area in each county from census
merge 1:1 fips using "`countyfile'"
drop if _merge==2
keep fips region censusarea


* add cropindex
foreach i in `croplist' {
  gen temp`i' = 1
}
reshape long temp, i(fips) j(cropindex)
drop temp

* get the average area harvested (acres) and compute share, convert to square miles like census area
merge 1:1 fips cropindex using temp
drop _merge
gen avshare = harvested/censusarea/640


bysort fips: egen tshare = sum(avshare)
sum tshare
tab fips if tshare>1
tab avshare cropindex if tshare>1


keep fips cropindex avshare tshare harvested
replace avshare=0 if avshare==.
replace avshare=1 if avshare>1
save "`readyfolder'average_shares.dta", replace


*------------------------------------------------------------------------------------------------------------
* prepare regression data
* get data for all states


use yields_temp, clear

* merge in county dummies
*merge m:1 fips using "`datafolder'processed/county_dummies.dta"
*keep if _merge==3
*drop _merge

gen ly = log(yield)


merge m:1 fips using "`regionfile'"
keep if _merge==3
drop _merge

merge m:1 fips cropindex using "`readyfolder'average_shares.dta"
keep if _merge==3
drop _merge

replace stfips = floor(fips/1000)

merge m:1 stfips using "`datafolder'processed/state_dummies.dta"
keep if _merge==3
drop _merge

gen t = year - 2010
su stindex
local stmax = r(max)
forvalues st = 1/`stmax' {
 gen yst`st' = dst`st'*t
}

gen harvested_temp = harvested*(year==2005)
bysort stfips cropindex region: egen st_harvested = total(harvested_temp)
drop harvested_temp

gen countiesinstate_temp = (harvested>100) & (year==2005) & (harvested!=.)
bysort stfips cropindex region: egen countiesinstate = total(countiesinstate_temp)
drop countiesinstate_temp

save "`datafolder'processed/county_data/reg_data.dta", replace

*------------------------------------------------------------------------------------------------------------
* Build the extended regression dataset used by the new full-sample spec (y=5).
* Mirrors reg_data.dta but skips the weather merge, so 1997-${LUC_ANALYSIS_END_YEAR}
* yields are retained instead of being capped at ${LUC_WEATHER_END_YEAR}.

use "`datafolder'processed/yields.dta", clear
destring yield, ignore(",") replace
do "`codefolder'yield_conversions.do"

merge m:1 fips using "`regionfile'"
keep if _merge==3
drop _merge

merge m:1 fips cropindex using "`readyfolder'average_shares.dta"
keep if _merge==3
drop _merge

gen ly = log(yield)
capture drop stfips
gen stfips = floor(fips/1000)

merge m:1 stfips using "`datafolder'processed/state_dummies.dta"
keep if _merge==3
drop _merge

gen t = year - 2010
su stindex
local stmax = r(max)
forvalues st = 1/`stmax' {
  gen yst`st' = dst`st'*t
}

gen harvested_temp = harvested*(year==2005)
bysort stfips cropindex region: egen st_harvested = total(harvested_temp)
drop harvested_temp

gen countiesinstate_temp = (harvested>100) & (year==2005) & (harvested!=.)
bysort stfips cropindex region: egen countiesinstate = total(countiesinstate_temp)
drop countiesinstate_temp

save "`datafolder'processed/county_data/reg_data_full.dta", replace

*------------------------------------------------------------------------------------------------------------
* REGRESSIONS
* county-level yields regressions

* note that specifications that leave out weather variables (but include trends)
* can be implicitly understood to control for climate trends
* ... the trend in yields in such specifications can be understood to capture both
* the effect of climate trends and the effect of other trends (e.g. technological change)
* on the other hand, specifications with the weather variables should be more precise,
* but their external validity is more limited


use "`datafolder'processed/county_data/reg_data.dta", clear

local ymax = "${LUC_WEATHER_END_YEAR}"
local ymin = "1997"

forvalues y = 1/4 {
* different possibilities for covariates and sample years
* note the currently available weather data ends in ${LUC_WEATHER_END_YEAR}
if `y'==1 {
  local xvars = "dd10 dd30 prec ddr10 ddr30"
}
if `y'==2 {
  local xvars = " "
}
if `y'==3 {
  local xvars = "dd10 dd30 prec ddr10 ddr30"
}
if `y'==4 {
  local xvars = " "
}
foreach i in `croplist' {
      * for y<=2, include state time trend if state has sufficient data:
      * at least 10 producing counties and 100k acres harvested in 2005
      * for each specification, do a version without these state-level
      * trends. For predicting yields for counties not in the regression,
      * it's much easier to avoid state-level trends because we're
      * going to use fixed effects from out-of-state counties, and the appropriate
      * value of the fixed effects depends on what the trend is.
      local xvars_temp = "`xvars'"
      if `y' <= 2 {
      forvalues st=1/`stmax' {
        su st_harvested if dst`st' == 1 & cropindex==`i' 
        local starea = r(max)
        su countiesinstate if dst`st' == 1 & cropindex==`i' 
        local stcounties = r(max)
        if (`starea' >= 100000) & (`starea'!=.) & (`stcounties'>=10) & (`stcounties'!=.) {
          local xvars_temp = "`xvars_temp' yst`st'"
        }
      }
      }
  display "`y'"
  display "`i'"
  areg ly t `xvars_temp' [aweight=harvested] if cropindex==`i' & year>=`ymin' & year<=`ymax', absorb(fips)

  predict fe_c`i'_y`y', d

  estimates save "`datafolder'processed/yield_estimates/'i`i'_y`y'", replace
}
}

*------------------------------------------------------------------------------------------------------------
* y=5b and y=6: matched-sample diagnostics with a 4-knot restricted natural
* cubic spline replacing the common linear time trend. State-specific trends
* remain linear; county FE and acreage weights unchanged. Both run on
* reg_data.dta (1997-${LUC_WEATHER_END_YEAR}) so the y=5b vs y=6 comparison
* cleanly isolates the contribution of the weather variables.

* compute matched-sample knots once, store as a numlist for reuse in the
* prediction frame
quietly mkspline t_splm = t, cubic nknots(4)
matrix kmat_m = r(knots)
local nk_m = colsof(kmat_m)
local knots_m = ""
forvalues j = 1/`nk_m' {
  local knots_m = "`knots_m' " + string(kmat_m[1,`j'])
}
display "matched-sample (1997-${LUC_WEATHER_END_YEAR}) knots: `knots_m'"
global LUC_KNOTS_MATCHED "`knots_m'"

forvalues yy = 1/2 {
  if `yy' == 1 {
    local spec = "5b"
    local xvars_base = ""
  }
  else {
    local spec = "6"
    local xvars_base = "dd10 dd30 prec ddr10 ddr30"
  }
  foreach i in `croplist' {
    local xvars_temp = "`xvars_base'"
    forvalues st = 1/`stmax' {
      su st_harvested if dst`st' == 1 & cropindex==`i'
      local starea = r(max)
      su countiesinstate if dst`st' == 1 & cropindex==`i'
      local stcounties = r(max)
      if (`starea' >= 100000) & (`starea'!=.) & (`stcounties'>=10) & (`stcounties'!=.) {
        local xvars_temp = "`xvars_temp' yst`st'"
      }
    }
    display "y=`spec' (matched sample, RCS-4) crop `i', covariates: `xvars_temp'"
    areg ly t_splm* `xvars_temp' [aweight=harvested] if cropindex==`i' & year>=`ymin' & year<=`ymax', absorb(fips)
    predict fe_c`i'_y`spec', d
    estimates save "`datafolder'processed/yield_estimates/'i`i'_y`spec'", replace
  }
}

drop t_splm*

keep fips cropindex year fe*
collapse (mean) fe*, by(fips)
save "`datafolder'processed/yield_estimates/yield_fes.dta", replace

*------------------------------------------------------------------------------------------------------------
* y=5: NEW preferred spec. RCS-4 common time trend, state-specific linear
* trends, county FE, no weather. Estimated on the full sample
* 1997-${LUC_ANALYSIS_END_YEAR} (no weather constraint), so it can use the
* most recent NASS yields directly.

use "`datafolder'processed/county_data/reg_data_full.dta", clear

local ymax_full = ${LUC_ANALYSIS_END_YEAR}

* compute knots from the full-sample t distribution
quietly mkspline t_spl5 = t, cubic nknots(4)
matrix kmat_5 = r(knots)
local nk_5 = colsof(kmat_5)
local knots_5 = ""
forvalues j = 1/`nk_5' {
  local knots_5 = "`knots_5' " + string(kmat_5[1,`j'])
}
display "y=5 (full-sample 1997-`ymax_full') knots: `knots_5'"
global LUC_KNOTS_Y5 "`knots_5'"

foreach i in `croplist' {
  local xvars_temp = ""
  forvalues st = 1/`stmax' {
    su st_harvested if dst`st' == 1 & cropindex==`i'
    local starea = r(max)
    su countiesinstate if dst`st' == 1 & cropindex==`i'
    local stcounties = r(max)
    if (`starea' >= 100000) & (`starea'!=.) & (`stcounties'>=10) & (`stcounties'!=.) {
      local xvars_temp = "`xvars_temp' yst`st'"
    }
  }
  display "y=5 (full sample 1997-`ymax_full', RCS-4) crop `i', covariates: `xvars_temp'"
  areg ly t_spl5* `xvars_temp' [aweight=harvested] if cropindex==`i' & year>=`ymin' & year<=`ymax_full', absorb(fips)
  predict fe_c`i'_y5, d
  estimates save "`datafolder'processed/yield_estimates/'i`i'_y5", replace
}

drop t_spl5*

keep fips cropindex year fe*
collapse (mean) fe*, by(fips)
save "`datafolder'processed/yield_estimates/yield_fes_y5.dta", replace

* merge full-sample y=5 FEs into the main yield_fes.dta
use "`datafolder'processed/yield_estimates/yield_fes.dta", clear
merge 1:1 fips using "`datafolder'processed/yield_estimates/yield_fes_y5.dta"
drop _merge
save "`datafolder'processed/yield_estimates/yield_fes.dta", replace

*------------------------------------------------------------------------------------------------------------
* mean weather variables by county and year
* let's take post-2010 because we're forecasting outcomes in recent years and we want to 
* capture recent climate patterns

use "`datafolder'processed/county_data/reg_data.dta", clear
keep year fips dd10 dd30 prec ddr10 ddr30 winter_county
collapse (mean) dd10 dd30 prec ddr10 ddr30, by(fips winter_county)
save "`datafolder'processed/county_data/weather_all_counties.dta", replace

*------------------------------------------------------------------------------------------------------------
* make list of counties which have non-trivial number of observations since 1997
* for a given crop in the NASS county-level observations


use "`datafolder'processed/county_data/reg_data.dta", clear

gen good_obs = (harvested > 100 & harvested!=. & year>=1997)
collapse (sum) good_obs, by(fips cropindex)

save "`datafolder'processed/county_data/good_obs.dta", replace

reshape wide good_obs, i(fips) j(cropindex)
merge 1:1 fips using "`regionfile'"
drop _merge region
sort fips
outsheet using "`datafolder'processed/county_data/good_obs.csv", names comma replace



*------------------------------------------------------------------------------------------------------------
* weights based on distances between counties 

use "`datafolder'processed/county_data/weather_all_counties.dta", clear
contract fips
drop _freq
merge 1:1 fips using "`countyloc'"
keep if _merge==3
drop _merge
* for some reason sign of longitude is reversed in this dataset
replace lon = -lon
keep fips lat lon

sort fips
save "`datafolder'processed/county_coordinates.dta", replace

gen zid = _n

save temp, replace
keep fips zid
save "`datafolder'processed/county_ids.dta", replace

use temp, clear
rename lat latz
rename lon lonz
gen ones =1 
drop fips
reshape wide latz lonz, i(ones) j(zid)
save "`datafolder'processed/county_coordinates_transpose2.dta", replace


use "`datafolder'processed/county_coordinates.dta", clear
gen ones = 1
merge m:1 ones using "`datafolder'processed/county_coordinates_transpose2.dta"
drop _merge 

merge 1:1 fips using "`datafolder'processed/county_ids.dta"
drop _merge 

su zid
local zmax = r(max)

forvalues z=1/`zmax' {
gen dlon = (lonz`z' - lon)
gen dlat = (latz`z' - lat)
gen a = (sin(dlat/2*_pi/180))^2 + cos(lat*_pi/180) * cos(latz`z'*_pi/180) * (sin(dlon/2*_pi/180))^2
  gen d`z' = 6373 * 2 * atan2( sqrt(a), sqrt(1-a) )
drop dlon dlat a
}
drop latz* lonz*
forvalues z=1/`zmax' {
  gen w`z' = 1/(1+d`z'/2)^2 if d`z'<160 
  replace w`z' = 0 if w`z'==.
  replace w`z' = 0 if zid==`z'
}
drop lat lon d*

save "`datafolder'processed/county_data/county_weights_all.dta", replace


*------------------------------------------------------------------------------------------------------------
* create dataset with desired structure

* list of counties
use "`regionfile'", clear

* add cropindex
foreach i in `croplist' {
  gen temp`i' = 1
}
reshape long temp, i(fips) j(cropindex)
drop temp

* add year
local analysis_start = ${LUC_ANALYSIS_START_YEAR}
local analysis_end = ${LUC_ANALYSIS_END_YEAR}
forvalues y = `analysis_start'/`analysis_end' {
  gen temp`y' = 1
}
reshape long temp, i(fips cropindex) j(year)
drop temp

merge m:1 fips cropindex using "`datafolder'processed/county_data/good_obs.dta"
drop _merge

save "`readyfolder'data_template.dta", replace



*------------------------------------------------------------------------------------------------------------
* yield predictions

* merge weather data into template
use "`readyfolder'data_template.dta", clear
merge m:1 fips using "`datafolder'processed/county_data/weather_all_counties.dta"
* there are a few counties which we don't have weather data for, drop them
* (all seem to be northeastern counties and DC)
keep if _merge==3
drop _merge


gen stfips = floor(fips/1000)
merge m:1 stfips using "`datafolder'processed/state_dummies.dta"
keep if _merge==3
drop _merge

gen t = year - 2010
su stindex
local stmax = r(max)
forvalues st = 1/`stmax' {
 gen yst`st' = dst`st'*t
}

merge m:1 fips using "`datafolder'processed/yield_estimates/yield_fes.dta"
drop _merge

* spline basis variables for the new specs. We use the same knots that were
* captured during estimation (stored as Stata globals in the regression block)
* so that the basis vectors match between estimation and prediction.
mkspline t_spl5 = t, cubic knots(${LUC_KNOTS_Y5})
mkspline t_splm = t, cubic knots(${LUC_KNOTS_MATCHED})

local speclist = "1 2 3 4 5 5b 6"
foreach y of local speclist {
  gen yhat_y`y' = .
  foreach i in `croplist' {
    gen lyhat_y`y' = .
    capture estimates use "`datafolder'processed/yield_estimates/'i`i'_y`y'"
    if !_rc {
      predict lyhat_temp
      replace lyhat_y`y' = lyhat_temp if cropindex==`i' & lyhat_y`y'==.
      drop lyhat_temp
    }

    * adjust for fixed effects (for counties with estimated fixed effects)
    gen lyhat_full_y`y' = lyhat_y`y' + fe_c`i'_y`y' if fe_c`i'_y`y'!=. & fe_c`i'_y`y'!=0 & good_obs>=`mingood'

    * get level back in tonnes/ha
    replace yhat_y`y' = exp(lyhat_full_y`y') if cropindex==`i' & yhat_y`y'==.
    drop lyhat_full_y`y' lyhat_y`y'
  }
}

drop t_spl5* t_splm*

keep fips cropindex year winter_county yhat*
order fips year cropindex yhat*
outsheet using "`readyfolder'expected_yields_full.csv", replace
save "`readyfolder'expected_yields_temp.dta", replace


*------------------------------------------------------------------------------------------------------------
* based on weights, impute yield predictions for counties without fixed effects

* countyindex goes to 3112; weights are available for the estimation counties.
* The imputation is a sparse matrix calculation, so do it in Python rather than
* materializing thousands of wide weight variables in Stata.
shell "${LUC_PYTHON}" "`codefolder'14_yield_impute.py"

* ----------------------------------------------------------
* now update yield predictions file
use "`readyfolder'expected_yields_temp.dta", clear
merge m:1 fips using "`datafolder'processed/county_ids.dta"
drop _merge

sort zid cropindex year
merge m:1 zid cropindex year using "`datafolder'processed/yimpute.data"
drop _merge


* note we can inspect whether imputations match actual predictions well
* with commands like these:
* for counties with their own fixed effects and forecasts, note that
* the imputations do not use their own fixed effect
* scatter yhat_y1 yimpute_y1 if cropindex==11 & year == 2015
* visually, i'm not super impressed with non-durum spring wheat (33),
* but it's quite small. all the others look pretty good

* fill in imputed predictions for counties without their own fixed effect.
* Only y=1..y=5 are imputed (the diagnostic y=5b/y=6 specs are kept as
* in-sample predictions for the comparison block below).
foreach y in 1 2 3 4 5 {
  gen yhat_base_y`y' = yhat_y`y'==.
  replace yhat_y`y' = yimpute_y`y' if yhat_y`y'==.
}

sort fips cropindex year
save "`readyfolder'expected_yields_full.dta", replace


* ----------------------------------------------------------
* save the version of predicted yields we want to use
* y=5 is the preferred spec: no weather variables (so the time trend
* implicitly absorbs climate change), 4-knot restricted natural cubic spline
* in t to allow nonlinear trends, county fixed effects, state-specific linear
* trends, estimated on the full available sample 1997-${LUC_ANALYSIS_END_YEAR}.

use "`readyfolder'expected_yields_full.dta", clear
rename yhat_y5 yhat
drop yhat_*
order fips year cropindex yhat
keep fips year cropindex yhat winter_county
sort fips cropindex year
save "`readyfolder'expected_yields.dta", replace


*------------------------------------------------------------------------------------------------------------
* Compare predicted yields under the two RCS-trend specifications:
*   y=5b -- no weather, RCS-4 common trend, state-specific linear trends, county FE
*   y=6  -- with weather, RCS-4 common trend, state-specific linear trends, county FE
* Both are estimated on the matched sample 1997-${LUC_WEATHER_END_YEAR} so the
* comparison cleanly isolates the contribution of the weather variables.
* R-squared is reported by crop over that window. Output is a small two-row
* appendix table (crop names, R-squared) plus a machine-readable CSV.

local diagdir "${LUC_OUTPUT_NONPUBLIC}yield_weather_diag/"
capture mkdir "`diagdir'"

use "`readyfolder'expected_yields_full.dta", clear
keep if year >= 1997 & year <= ${LUC_WEATHER_END_YEAR}
keep if yhat_y5b != . & yhat_y6 != .

local crops    = "11 12 21 31 32 33 34 35 41 51 52"
local cropnames = `" "Corn" "Sorghum" "Soybeans" "Winter wheat" "Durum wheat" "Other spring wheat" "Barley" "Oats" "Rice" "Upland cotton" "Pima cotton" "'

tempname r2csv
file open `r2csv' using "`diagdir'r2_y5b_vs_y6_by_crop.csv", write replace
file write `r2csv' "cropindex,crop,r2,n" _n

tempname r2tex
file open `r2tex' using "`diagdir'r2_y5b_vs_y6_by_crop.tex", write replace
file write `r2tex' "% R-squared between yhat_y5b (RCS-4 trend, no weather) and yhat_y6 (RCS-4 trend, with weather)," _n
file write `r2tex' "% by crop, over the matched estimation window 1997-${LUC_WEATHER_END_YEAR}." _n
file write `r2tex' "\begin{tabular}{l*{11}{c}}" _n
file write `r2tex' "\toprule" _n
* row 1: crop names
file write `r2tex' "Crop"
foreach nm of local cropnames {
  file write `r2tex' " & `nm'"
}
file write `r2tex' " \\" _n
file write `r2tex' "\midrule" _n
* row 2: R-squared values
file write `r2tex' "$ R^2 $"
local k = 0
foreach c of local crops {
  local k = `k' + 1
  local nm : word `k' of `cropnames'
  quietly corr yhat_y5b yhat_y6 if cropindex==`c'
  local r = r(rho)
  local n = r(N)
  local r2 = `r'*`r'
  file write `r2tex' " & " %5.3f (`r2')
  file write `r2csv' "`c',`nm'," %9.6f (`r2') ",`n'" _n
}
file write `r2tex' " \\" _n
file write `r2tex' "\bottomrule" _n
file write `r2tex' "\end{tabular}" _n
file close `r2tex'
file close `r2csv'

display as text "Wrote `diagdir'r2_y5b_vs_y6_by_crop.tex"
display as text "Wrote `diagdir'r2_y5b_vs_y6_by_crop.csv"
