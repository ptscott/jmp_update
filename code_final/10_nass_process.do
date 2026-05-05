* format NASS data for use 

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

* first, area planted
import delimited "`datafolder'processed/area_planted.txt", clear
local j = 1
foreach x in SOURCE_DESC SECTOR_DESC GROUP_DESC COMMODITY_DESC CLASS_DESC PRODN_PRACTICE_DESC UTIL_PRACTICE_DESC STATISTICCAT_DESC UNIT_DESC SHORT_DESC DOMAIN_DESC DOMAINCAT_DESC AGG_LEVEL_DESC STATE_ANSI STATE_FIPS_CODE STATE_ALPHA STATE_NAME ASD_CODE ASD_DESC COUNTY_ANSI COUNTY_CODE COUNTY_NAME REGION_DESC ZIP_5 WATERSHED_CODE WATERSHED_DESC CONGR_DISTRICT_CODE COUNTRY_CODE COUNTRY_NAME LOCATION_DESC YEAR FREQ_DESC BEGIN_CODE END_CODE REFERENCE_PERIOD_DESC WEEK_ENDING LOAD_TIME VALUE CV_ {
    rename v`j' `x'
    local ++j
}


drop if STATE_ANSI==.
drop if COUNTY_ANSI==.


* avoid redundant breakdown by practice 
bysort COMMODITY_DESC STATE_ANSI COUNTY_ANSI YEAR: gen obs = _n
bysort COMMODITY_DESC STATE_ANSI COUNTY_ANSI YEAR: gen nobs = _N
keep if nobs==1| PRODN_PRACTICE_DESC=="ALL PRODUCTION PRACTICES"


* avoid redundant crop categorization
drop obs nobs
bysort COMMODITY_DESC STATE_ANSI COUNTY_ANSI YEAR: gen obs = _n
bysort COMMODITY_DESC STATE_ANSI COUNTY_ANSI YEAR: gen nobs = _N
keep if nobs==1| CLASS_DESC=="ALL CLASSES"


* avoid redundant acreage descriptions
drop obs nobs
bysort COMMODITY_DESC STATE_ANSI COUNTY_ANSI YEAR: gen obs = _n
bysort COMMODITY_DESC STATE_ANSI COUNTY_ANSI YEAR: gen nobs = _N
keep if nobs==1| STATISTICCAT_DESC=="AREA PLANTED, NET "


drop obs nobs
destring VALUE, ignore(",(D)") replace
* this creates 108 missing values, probably for places with very small acreage counts and disclosure issues (it's only for lentils and peas)

* cdl combines WV and VA -- let's do that here, too
replace STATE_ANSI = 51 if STATE_ANSI==54
replace STATE_NAME = "VIRGINIA" if STATE_NAME=="WEST VIRGINIA"

collapse (sum) VALUE, by(STATE_ANSI STATE_NAME YEAR)

rename STATE_ANSI statefips
rename YEAR year
rename VALUE planted
label variable planted "Planted acres"

save "`datafolder'processed/nass_planted_by_state.dta", replace

*---------------------------------------------

* next, prices received
import delimited "`datafolder'processed/preceived.txt", clear

keep if v8=="PRICE RECEIVED"
keep if v32=="ANNUAL"
keep if v35=="MARKETING YEAR"

gen keeper = 0 
replace keeper = 1 if v10=="CORN, GRAIN - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="SORGHUM, GRAIN - PRICE RECEIVED, MEASURED IN $ / CWT"
replace keeper = 1 if v10=="SOYBEANS - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="WHEAT, WINTER - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="WHEAT, SPRING, DURUM - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="WHEAT, SPRING, (EXCL DURUM) - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="BARLEY - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="OATS - PRICE RECEIVED, MEASURED IN $ / BU"
replace keeper = 1 if v10=="RICE - PRICE RECEIVED, MEASURED IN $ / CWT"
replace keeper = 1 if v10=="COTTON, PIMA - PRICE RECEIVED, MEASURED IN $ / LB"
replace keeper = 1 if v10=="COTTON, UPLAND - PRICE RECEIVED, MEASURED IN $ / LB"

keep if keeper
drop keeper


rename v30 state
rename v31 year
rename v38 price

encode v10, gen(crop)

* make sure we don't have duplicates
bysort state year crop: gen nobs = _N
tab nobs
drop nobs crop

rename v10 dataitem
replace dataitem = lower(dataitem)
do "`codefolder'classifyNassCrops.2.do"

order state cropindex crop year price
keep state year cropindex crop subcrop price

sort state cropindex year

destring price, replace

save "`datafolder'processed/preceived.dta", replace

* bysort cropindex: count if state=="US TOTAL" & year>=2000

*---------------------------------------------
* yields

import delimited "`datafolder'processed/yields.txt", clear


gen cropindex =.

replace cropindex = 11 if v10=="CORN, GRAIN - YIELD, MEASURED IN BU / ACRE"
replace cropindex = 12 if v10=="SORGHUM, GRAIN - YIELD, MEASURED IN BU / ACRE"

replace cropindex = 21 if v10=="SOYBEANS - YIELD, MEASURED IN BU / ACRE"

replace cropindex = 31 if v10=="WHEAT, WINTER - YIELD, MEASURED IN BU / ACRE"
replace cropindex = 32 if v10=="WHEAT, SPRING, DURUM - YIELD, MEASURED IN BU / ACRE"
replace cropindex = 33 if v10=="WHEAT, SPRING, (EXCL DURUM) - YIELD, MEASURED IN BU / ACRE"
replace cropindex = 34 if v10=="BARLEY - YIELD, MEASURED IN BU / ACRE"
replace cropindex = 35 if v10=="OATS - YIELD, MEASURED IN BU / ACRE"

replace cropindex = 41 if v10=="RICE - YIELD, MEASURED IN LB / ACRE"

replace cropindex = 51 if v10=="COTTON, UPLAND - YIELD, MEASURED IN LB / ACRE"
replace cropindex = 52 if v10=="COTTON, PIMA - YIELD, MEASURED IN LB / ACRE"


keep if v13=="COUNTY"
keep if v32=="ANNUAL"


rename v30 state
rename v31 year
rename v38 yield
rename v14 stfips
rename v20 cofips

gen fips = stfips*1000 + cofips

keep if cropindex!=.
keep if fips!=.

bysort fips cropindex year: gen nobs = _N
drop nobs

keep year fips cropindex yield
save "`datafolder'processed/yields.dta", replace



*---------------------------------------------
* area planted and harvested

import delimited "`datafolder'processed/area.txt", clear

gen cropindex =.

* harvested
replace cropindex = 11 if v10=="CORN, GRAIN - ACRES HARVESTED"
replace cropindex = 12 if v10=="SORGHUM, GRAIN - ACRES HARVESTED"

replace cropindex = 21 if v10=="SOYBEANS - ACRES HARVESTED"

replace cropindex = 31 if v10=="WHEAT, WINTER - ACRES HARVESTED"
replace cropindex = 32 if v10=="WHEAT, SPRING, DURUM - ACRES HARVESTED"
replace cropindex = 33 if v10=="WHEAT, SPRING, (EXCL DURUM) - ACRES HARVESTED"
replace cropindex = 34 if v10=="BARLEY - ACRES HARVESTED"
replace cropindex = 35 if v10=="OATS - ACRES HARVESTED"

replace cropindex = 41 if v10=="RICE - ACRES HARVESTED"

replace cropindex = 51 if v10=="COTTON, UPLAND - ACRES HARVESTED"
replace cropindex = 52 if v10=="COTTON, PIMA - ACRES HARVESTED"



* planted
replace cropindex = 11 if v10=="CORN - ACRES PLANTED"
replace cropindex = 12 if v10=="SORGHUM - ACRES PLANTED"

replace cropindex = 21 if v10=="SOYBEANS - ACRES PLANTED"

replace cropindex = 31 if v10=="WHEAT, WINTER - ACRES PLANTED"
replace cropindex = 32 if v10=="WHEAT, SPRING, DURUM - ACRES PLANTED"
replace cropindex = 33 if v10=="WHEAT, SPRING, (EXCL DURUM) - ACRES PLANTED"
replace cropindex = 34 if v10=="BARLEY - ACRES PLANTED"
replace cropindex = 35 if v10=="OATS - ACRES PLANTED"

replace cropindex = 41 if v10=="RICE - ACRES PLANTED"

replace cropindex = 51 if v10=="COTTON, UPLAND - ACRES PLANTED"
replace cropindex = 52 if v10=="COTTON, PIMA - ACRES PLANTED"

drop if cropindex==.

keep if v13=="COUNTY"
keep if v32=="ANNUAL"
keep if v1=="SURVEY"


rename v30 state
rename v31 year
rename v38 area
rename v14 stfips
rename v20 cofips

gen fips = stfips*1000 + cofips

keep if fips!=.


gen type = 1 if regexm(v10,"PLANTED")
replace type = 2 if regexm(v10,"HARVESTED")


bysort fips cropindex year type: gen nobs = _N
drop nobs

keep year fips cropindex area type

reshape wide area, i(cropindex fips year) j(type)

rename area1 planted
rename area2 harvested


save "`datafolder'processed/area.dta", replace
