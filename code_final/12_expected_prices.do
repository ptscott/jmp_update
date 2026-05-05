* expected_prices.do
* ptscott
* estimate forecasting model based on CBOT prices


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
* get CPI ready to merge with other data
* measure things in Dec 2016 prices


insheet using "`cpifile'", clear
gen t = date(date,"MDY")
gen year = yofd(t)
gen month = month(t)
rename cpiaucsl cpi
replace cpi = cpi/241.43201
keep year month cpi
save "`readyfolder'cpi_monthly.dta", replace

* we'll take december 1 values as the annual cpi values
* most of the crop prices we're studying here correspond to 
* observations late in the year
keep if month==12
drop month
save "`readyfolder'cpi.dta", replace



*------------------------------------------------------------------------------------------------------------
* prepare indexmudi spot price data

foreach comm in corn beans wheat riz cotton {

	insheet using "`commfolder'`comm'.csv" , names comma clear
	gen plant = 0
	replace plant = 1 if regexm(month,"Feb")
	replace plant = 1 if regexm(month,"Mar")
	replace plant = 2 if regexm(month,"Aug")
	replace plant = 2 if regexm(month,"Sep")
	replace plant = 3 if  regexm(month,"Dec")

	gen year = regexs(2) if regexm(month, "^([^0-9]*)([0-9]+)([^0-9]*)$")
	destring year, replace

	replace year = year+1900 if year>90
	replace year = year+2000 if year<=30


	rename month date
	gen month = 1 if regexm(date,"Jan")
	replace month = 2 if regexm(date,"Feb")
	replace month = 3 if regexm(date,"Mar")
	replace month = 4 if regexm(date,"Apr")
	replace month = 5 if regexm(date,"May")
	replace month = 6 if regexm(date,"Jun")
	replace month = 7 if regexm(date,"Jul")
	replace month = 8 if regexm(date,"Aug")
	replace month = 9 if regexm(date,"Sep")
	replace month = 10 if regexm(date,"Oct")
	replace month = 11 if regexm(date,"Nov")
	replace month = 12 if regexm(date,"Dec")

	* deflate
	merge m:1 year month using "`readyfolder'cpi_monthly.dta"
	keep if _merge==3
	drop _merge
	replace price = price/cpi
	drop cpi

	drop if plant==0
	gen planting = "sp" if plant==1
	replace planting = "fa" if plant==2
	replace planting = "de" if plant==3
	keep price planting year
	collapse (mean) price, by(planting year)

	* year should be year we're forecasting
	replace year = year+1 if planting=="fa" | planting=="de"

	order planting year price
	sort year planting
	rename price p`comm'
	save "`datafolder'returns/`comm'_prices.dta", replace

}


use "`datafolder'returns/corn_prices.dta", clear
order year planting
foreach comm in beans wheat riz cotton {
  merge 1:1 year planting using "`datafolder'returns/`comm'_prices.dta"
  keep if _merge==3
  drop _merge
}
save "`datafolder'returns/clean_prices.dta", replace

use "`datafolder'returns/clean_prices.dta", clear
keep if planting=="sp"
drop planting
save "`datafolder'returns/spring_prices.dta", replace

use "`datafolder'returns/clean_prices.dta", clear
keep if planting=="fa"
drop planting
save "`datafolder'returns/fall_prices.dta", replace


use "`datafolder'returns/clean_prices.dta", clear
keep if planting=="de"
drop planting
save "`datafolder'returns/dec_prices.dta", replace

*------------------------------------------------------------------------------------------------------------
* prepare future price data
* keep feburary prices for year of delivery,
* august and december prices for year before delivery


foreach fut in corn beans wheat oats cotton {
	* given the commodity, define which delivery month we're looking at
	* and the file name to load
	local ymin = "1979"
	if "`fut'" == "corn" {
	local str = "cbt_corn"
	local cmon = "dec"
	}
	else if "`fut'" == "beans" {
	local str = "cbt_soy"
	local cmon = "nov"
	}
	else if "`fut'" == "wheat" {
	local str = "cbt_wheat"
	local cmon = "dec"
	}
	else if "`fut'" == "oats" {
	local str = "cbt_oats"
	local cmon = "dec"
	}
	else if "`fut'" == "cotton" {
	local str = "ice_cotton"
	local cmon = "dec"
	local ymin = "1986"
	}

	insheet using "`futuresfolder'`str'_kg.csv", names comma clear

	* keep only relevant contract month
	keep date `cmon'*
  
	* format date variable
	rename date datestr
	gen date = date(datestr,"YMD")
	format date %td
	gen year = yofd(date)
	gen month = month(date)
	gen day = day(date)
	destring `cmon'*, replace
	drop datestr
  
	* keep months corresponding to spring and fall and dec planting
	order date day mon year
	sort date day mon year
	keep if (mon==2 | mon==3 | mon==8 | mon==9 | mon ==12) & year>=1979

	* deflate
	merge m:1 year month using "`readyfolder'/cpi_monthly.dta"
	keep if _merge==3
	drop _merge
	forvalues i = 1979/${LUC_ANALYSIS_END_YEAR} {
		capture confirm variable `cmon'`i'
		if !_rc {
			replace `cmon'`i' = `cmon'`i'/cpi
		}
	}
	drop cpi
	
	* planting season indicator
	gen planting = "sp" if mon==2 | mon==3 
	replace planting = "fa" if mon==8 | mon==9
	replace planting = "de" if mon==12
	drop mon

	* collapse by month
	collapse (mean) `cmon'* , by(year planting)

	* delivery year variable
	reshape long `cmon', i(year planting) j(dyear)
	rename `cmon' p`fut'
	
	* drop superfluous rows
	* for winter planting, keep prices from year before the delivery year
	rename year obsyear	
	keep if (obsyear==dyear & planting=="sp") | (obsyear==dyear-1 & planting=="fa") | (obsyear==dyear-1 & planting=="de") | (obsyear==dyear-1 & planting=="sp") | (obsyear==dyear-2 & planting=="fa") | (obsyear==dyear-2 & planting=="de")
				
	* year will be delivery year for spring
	* year is year before delivery year for fall, dec 			
	gen year = dyear if (obsyear==dyear & planting=="sp") | (obsyear==dyear-1 & planting=="fa")	 | (obsyear==dyear-1 & planting=="de")	
	
	* we'll also have observations of the contract for delivery after the following year's growing season, "fp"
	* so pcorn is the corn's futures price for delivery after the upcoming growing season
	* fpcorn is corn's futures price for a year after that
	replace year = dyear-1 if (obsyear==dyear-1 & planting=="sp") | (obsyear==dyear-2 & planting=="fa") | (obsyear==dyear-2 & planting=="de")
	gen temp = 1 if year==dyear
	replace temp = 2 if year==dyear-1
	drop dyear obsyear
	reshape wide p`fut', i(year planting) j(temp)
	rename p`fut'1 p`fut'
	rename p`fut'2 fp`fut'
	
	save "`datafolder'returns/`fut'_futures.dta", replace
}



use "`datafolder'returns/corn_futures.dta", clear
order year planting
foreach fut in beans wheat oats cotton {
  merge 1:1 year planting using "`datafolder'returns/`fut'_futures.dta"
  keep if _merge==3
  drop _merge
}
save "`datafolder'returns/clean_futures.dta", replace

use "`datafolder'returns/clean_futures.dta", clear
keep if planting=="sp"
drop planting
save "`datafolder'returns/spring_futures.dta", replace

use "`datafolder'returns/clean_futures.dta", clear
keep if planting=="fa"
drop planting
save "`datafolder'returns/fall_futures.dta", replace

use "`datafolder'returns/clean_futures.dta", clear
keep if planting=="de"
drop planting
save "`datafolder'returns/dec_futures.dta", replace

*------------------------------------------------------------------------------------------------------------
* received prices for major crops

use "`datafolder'raw/state_codes.dta", clear
replace name = lower(name)
save temp, replace

use "`preceived'", clear

drop if crop==.

* most things have price received in $/bu and yields in bu
* sorghum has  price in $/cwt and yield in bu
* rice has price in $/cwt and yield in lb
* cotton has price in $/lb and yield in lb
* all futures prices have been converged to /kg

rename state name
replace name = lower(name)
merge m:1 name using temp

rename fips stfips
replace stfips = 99 if name=="us total"
rename price p
destring p, replace ignore("(SDNAX)")
rename name state
keep year state stfips crop subcrop cropindex p
keep if year>=${LUC_ANALYSIS_START_YEAR} & year<=${LUC_ANALYSIS_END_YEAR}
drop if state=="other states" | state=="alaska"

* convert to real prices
merge m:1 year using "`readyfolder'cpi.dta"
keep if _merge==3
drop _merge
replace p = p/cpi
drop cpi


* convert to $/tonne
* sorghum, rice are /cwt. cotton is /lb. others are /bu
replace p = p/56*2.204623*1000 if cropindex==11 
replace p = p/100*2.204623*1000 if cropindex==12 
replace p = p/60*2.204623*1000 if cropindex==21 
replace p = p/60*2.204623*1000 if cropindex==31 
replace p = p/60*2.204623*1000 if cropindex==32 
replace p = p/60*2.204623*1000 if cropindex==33 
replace p = p/48*2.204623*1000 if cropindex==34 
replace p = p/32*2.204623*1000 if cropindex==35 
replace p = p/100*2.204623*1000 if cropindex==41 
replace p = p*2.204623*1000 if cropindex==51
replace p = p*2.204623*1000 if cropindex==52


* have rows for blank observations
reshape wide p, i(stfips cropindex) j(year)
reshape long p, i(stfips cropindex) j(year)

save "`datafolder'returns/prices_received.dta", replace

*------------------------------------------------------------------------------------------------------------
* ERS public season-average price forecasts.
* These are national MYA forecasts, so they are only merged by crop-year.
* Information timing:
*   spring: latest ERS forecast available on/before Mar 31 of crop year
*   fall:   latest ERS forecast available on/before Sep 30 before crop year
*   dec:    latest ERS forecast available on/before Dec 31 before crop year

capture confirm file "`datafolder'returns/ers_price_forecasts_clean.csv"
if !_rc {
	import delimited using "`datafolder'returns/ers_price_forecasts_clean.csv", clear stringcols(_all)
	gen forecast_date = date(model_forecast_date, "YMD")
	format forecast_date %td
	destring marketing_year mya_price_model_forecast ers_price_nominal_tonne forecast_year forecast_month forecast_day, replace force

	rename marketing_year myear
	rename ers_price_nominal_tonne ep_ers_nominal

	rename forecast_year year
	rename forecast_month month
	merge m:1 year month using "`readyfolder'cpi_monthly.dta"
	keep if _merge==3
	drop _merge
	rename year forecast_year
	rename month forecast_month

	gen ep_ers_real = ep_ers_nominal/cpi

	tempfile ers_base ers_map ers_ep ers_fep
	keep commodity futures_model_type futures_exchange myear forecast_date ep_ers_real mya_price_model_forecast price_unit
	save `ers_base', replace

	clear
	save `ers_map', replace emptyok

	use `ers_base', clear
	keep if commodity=="Corn"
	gen cropindex = 11
	append using `ers_map'
	save `ers_map', replace

	use `ers_base', clear
	keep if commodity=="Soybeans"
	gen cropindex = 21
	append using `ers_map'
	save `ers_map', replace

	use `ers_base', clear
	keep if commodity=="Wheat"
	gen rowid = _n
	expand 3
	bysort rowid: gen cropindex = 30 + _n
	drop rowid
	append using `ers_map'
	save `ers_map', replace

	use `ers_base', clear
	keep if commodity=="Cotton"
	gen cropindex = 51
	append using `ers_map'
	save `ers_map', replace

	foreach season in spring fall dec {
		use `ers_map', clear
		gen year = myear
		if "`season'"=="spring" {
			gen cutoff_date = mdy(3,31,year)
		}
		else if "`season'"=="fall" {
			gen cutoff_date = mdy(9,30,year-1)
		}
		else if "`season'"=="dec" {
			gen cutoff_date = mdy(12,31,year-1)
		}
		format cutoff_date %td
		keep if forecast_date <= cutoff_date
		sort cropindex year forecast_date
		by cropindex year: keep if _n==_N
		keep cropindex year forecast_date cutoff_date ep_ers_real
		rename forecast_date ers_forecast_date
		rename ep_ers_real ep_ers
		save `ers_ep', replace

		use `ers_map', clear
		gen year = myear - 1
		if "`season'"=="spring" {
			gen cutoff_date = mdy(3,31,year)
		}
		else if "`season'"=="fall" {
			gen cutoff_date = mdy(9,30,year-1)
		}
		else if "`season'"=="dec" {
			gen cutoff_date = mdy(12,31,year-1)
		}
		format cutoff_date %td
		keep if forecast_date <= cutoff_date
		sort cropindex year forecast_date
		by cropindex year: keep if _n==_N
		keep cropindex year forecast_date ep_ers_real
		rename forecast_date ers_fep_forecast_date
		rename ep_ers_real fep_ers
		save `ers_fep', replace

		use `ers_ep', clear
		merge 1:1 cropindex year using `ers_fep'
		drop _merge
		gen source = "ERS Season-Average Price Forecasts"
		save "`datafolder'returns/expected_prices_`season'.ers.dta", replace
	}
}

*------------------------------------------------------------------------------------------------------------
* expected prices based on planting season spot prices

local croplist = "11 12 21 31 32 33 34 35 41 51 52"

* do this for both seasons
foreach season in spring fall dec {
use "`datafolder'returns/prices_received.dta", clear

* merge in spot price data from appropriate month
merge m:1 year using "`datafolder'returns/`season'_prices.dta"
drop _merge

*  create predicted prices on the basis of historical linear relationship between prices received and futures prices
* for each year, use linear relationship observed since 1992
gen ep = .
gen fep = .
gen lep = .
egen panelvar = group(stfips cropindex)
xtset panelvar year
foreach i in `croplist' {
	if (`i'== 11 | `i' == 12) {
		* corn and sorghum use corn futures as reference
		local ref = "pcorn"
	}
	if `i'== 21 {
		* soybeans
		local ref = "pbeans"
	}
	if (`i'==31 | `i' == 32 | `i' == 33 | `i' == 34 | `i' == 35) {
		* wheat, barley, oats use wheat futures as reference
		local ref = "pwheat"
	}
	if `i'==41 {
		* rice
		local ref = "priz"
	}
	if (`i'==51 | `i' == 52) {
		* cotton
		local ref = "pcotton"
	}
	* regression for each state
	forvalues st=1/56 {
		capture reg p `ref' if cropindex==`i' & stfips==`st'
		if !_rc {
		if (e(N) >= 10 ) {
			predict eptemp if cropindex==`i' & stfips==`st'
			replace ep = eptemp if cropindex==`i' & stfips==`st'
			drop eptemp
		}
		}
	}
	* also do it for the US average price
	capture reg p `ref' if cropindex==`i' & stfips==99
	if !_rc {
		predict eptemp if cropindex==`i' & stfips==99
		replace ep = eptemp if cropindex==`i' & stfips==99
		drop eptemp
	}

	* now regression using two years ago planting season price
	gen  l`ref' = L.`ref'

	forvalues st=1/56 {
		capture reg p l`ref' if cropindex==`i' & stfips==`st'
		if !_rc {
		if (e(N) >= 10 ) {
			predict eptemp if cropindex==`i' & stfips==`st'
			replace lep = eptemp if cropindex==`i' & stfips==`st'
			replace fep = F.lep if cropindex==`i' & stfips==`st'
			drop eptemp
		}
		}
	}
	* also do it for the US average price
	reg p l`ref' if cropindex==`i' & stfips==99
	if !_rc {
		predict eptemp if cropindex==`i' & stfips==99
		replace lep = eptemp if cropindex==`i' & stfips==99
		replace fep = F.lep if cropindex==`i' & stfips==99
		drop eptemp
	}
	drop l`ref'
* end of foreach crop
}
keep if year>=1997
drop lep panelvar
save "`datafolder'returns/expected_prices_`season'.spot.dta", replace

* end of foreach season
}


*------------------------------------------------------------------------------------------------------------
* expected prices based on planting season futures prices


* do this for each season
foreach season in spring fall dec {
use "`datafolder'returns/prices_received.dta", clear

* merge in futures price data from appropriate month
merge m:1 year using "`datafolder'returns/`season'_futures.dta"
drop _merge

*  create predicted prices on the basis of historical linear relationship between prices received and futures prices
* for each year, use linear relationship observed since 1992
gen ep = .
gen fep = .
gen lep = .
egen panelvar = group(stfips cropindex)
xtset panelvar year
foreach i in `croplist' {
	display "`season'"
	display "`i'"
	if (`i'== 11 | `i' == 12) {
		* corn and sorghum use corn futures as reference
		local ref = "pcorn"
	}
	if `i'== 21 {
		* soybeans
		local ref = "pbeans"
	}
	if (`i'==31 | `i' == 32 | `i' == 33 | `i' == 34 | `i' == 41) {
		* wheat, barley, rice use wheat futures as reference
		local ref = "pwheat"
	}
	if `i'==35 {
		* oats
		local ref = "poats"
	}
	if (`i'==51 | `i' == 52) {
		* cotton
		local ref = "pcotton"
	}
	* regression for each state
	forvalues st=1/56 {
		capture reg p `ref' if cropindex==`i' & stfips==`st'
		if !_rc {
		if (e(N) >= 10 ) {
			predict eptemp if cropindex==`i' & stfips==`st'
			replace ep = eptemp if cropindex==`i' & stfips==`st'
			drop eptemp
		}
		}
	}
	* also do it for the US average price
	capture reg p `ref' if cropindex==`i' & stfips==99
	if !_rc {
		predict eptemp if cropindex==`i' & stfips==99
		replace ep = eptemp if cropindex==`i' & stfips==99
		drop eptemp
	}

	* now regression using two years ago planting season price
	gen  l`ref' = L.`ref'

	forvalues st=1/56 {
		capture reg p l`ref' if cropindex==`i' & stfips==`st'
		if !_rc {
		if (e(N) >= 10 ) {
			predict eptemp if cropindex==`i' & stfips==`st'
			replace lep = eptemp if cropindex==`i' & stfips==`st'
			replace fep = F.lep if cropindex==`i' & stfips==`st'
			drop eptemp
		}
		}
	}
	* also do it for the US average price
	reg p l`ref' if cropindex==`i' & stfips==99
	if !_rc {
		predict eptemp if cropindex==`i' & stfips==99
		replace lep = eptemp if cropindex==`i' & stfips==99
		replace fep = F.lep if cropindex==`i' & stfips==99
		drop eptemp
	}
	drop l`ref'
* end of foreach crop
}
keep if year>=1997
drop lep panelvar
save "`datafolder'returns/expected_prices_`season'.fut.dta", replace

* end of foreach season
}




*------------------------------------------------------------------------------------------------------------
* Main expected prices: public spot-price forecasts.
* Futures-based forecasts remain available in expected_prices_*.fut.dta for
* the optional nonpublic comparison exercise, but downstream main results use
* expected_prices_*.dta, which is now just the spot-based public forecast.

foreach season in spring fall dec {
	use "`datafolder'returns/expected_prices_`season'.spot.dta", clear
	save "`datafolder'returns/expected_prices_`season'.dta", replace
}



* all forecasts
use "`datafolder'returns/expected_prices_spring.dta", clear
gen mon = 3
append using  "`datafolder'returns/expected_prices_fall.dta"
replace mon = 9 if mon==.
append using  "`datafolder'returns/expected_prices_dec.dta"
replace mon = 12 if mon==.
sort stfips cropindex year mon
save "`datafolder'returns/expected_prices.dta", replace



* -------------------------------------------------------------------------------
* drop forward prices, wide shape

use "`datafolder'returns/expected_prices.dta", clear
keep stfips cropindex year ep mon
reshape wide ep, i(stfips cropindex year) j(mon)
rename ep3 ep_spring
rename ep9 ep_fall
rename ep12 ep_dec
save "`datafolder'returns/expected_prices_wide.dta", replace
