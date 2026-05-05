* Nonpublic price-forecast comparison for footnote values.
* Run after 11_ers_price_forecasts.py and 12_expected_prices.do.
*
* This file writes only to output_nonpublic. It does not feed any main-pipeline
* outputs. Main-pipeline expected returns use the public spot forecasts saved as
* expected_prices_<season>.dta by 12_expected_prices.do.

clear all
version 17
set more off

capture noisily do "project_paths.do"
if _rc {
    do "code_final/project_paths.do"
}

local datafolder      "${LUC_DATA}"
local outfolder       "${LUC_OUTPUT_NONPUBLIC}"

capture mkdir "`outfolder'"

tempfile comparisons
clear
gen season = ""
save `comparisons', replace emptyok

foreach season in spring fall dec {
    use "`datafolder'returns/expected_prices_`season'.fut.dta", clear
    keep stfips state cropindex year p ep fep
    rename ep ep_futures
    rename fep fep_futures
    rename p realized_price

    merge 1:1 stfips cropindex year using "`datafolder'returns/expected_prices_`season'.spot.dta", keep(match master) nogen keepusing(ep fep)
    rename ep ep_spot
    rename fep fep_spot

    capture confirm file "`datafolder'returns/expected_prices_`season'.ers.dta"
    if !_rc {
        merge m:1 cropindex year using "`datafolder'returns/expected_prices_`season'.ers.dta", keep(match master) nogen keepusing(ep_ers ers_forecast_date cutoff_date)
    }
    else {
        gen ep_ers = .
        gen ers_forecast_date = .
        gen cutoff_date = .
    }

    gen season = "`season'"
    append using `comparisons'
    save `comparisons', replace
}

use `comparisons', clear
drop if season==""
drop if cropindex==.
keep if year >= ${LUC_ANALYSIS_START_YEAR} & year <= ${LUC_ANALYSIS_END_YEAR}

gen err_spot = ep_spot - realized_price
gen err_futures = ep_futures - realized_price
gen err_ers = ep_ers - realized_price

gen sq_err_spot = err_spot^2
gen sq_err_futures = err_futures^2
gen sq_err_ers = err_ers^2

save "`outfolder'price_forecast_comparison_panel.dta", replace
export delimited using "`outfolder'price_forecast_comparison_panel.csv", replace

* RMSE values are computed on the common ERS sample, since ERS forecasts are
* only available for corn, soybeans, wheat, and upland cotton.
preserve
    keep if realized_price!=. & ep_spot!=. & ep_futures!=. & ep_ers!=.

    quietly summarize sq_err_spot
    local rmse_spot = sqrt(r(mean))
    quietly summarize sq_err_futures
    local rmse_futures = sqrt(r(mean))
    quietly summarize sq_err_ers
    local rmse_ers = sqrt(r(mean))
    quietly count
    local rmse_n = r(N)

    file open f using "`outfolder'rmse_spot.txt", write replace
    file write f "RMSE, public spot forecast, common ERS sample" _n
    file write f "N = `rmse_n'" _n
    file write f %12.6f (`rmse_spot') _n
    file close f

    file open f using "`outfolder'rmse_futures.txt", write replace
    file write f "RMSE, futures-based forecast, common ERS sample" _n
    file write f "N = `rmse_n'" _n
    file write f %12.6f (`rmse_futures') _n
    file close f

    file open f using "`outfolder'rmse_ers.txt", write replace
    file write f "RMSE, ERS SAP forecast, common ERS sample" _n
    file write f "N = `rmse_n'" _n
    file write f %12.6f (`rmse_ers') _n
    file close f
restore

* R2 between the futures-based and spot-based forecasts is computed on all
* crop-season-state-year observations for which both forecasts exist.
preserve
    keep if ep_spot!=. & ep_futures!=.
    correlate ep_spot ep_futures
    local r2 = r(rho)^2
    quietly count
    local r2_n = r(N)

    file open f using "`outfolder'r2_futures_spot.txt", write replace
    file write f "R-squared between futures-based and public spot forecasts, all common forecast observations" _n
    file write f "N = `r2_n'" _n
    file write f %12.6f (`r2') _n
    file close f
restore

* Also save a compact CSV for auditing the footnote values.
preserve
    keep if realized_price!=. & ep_spot!=. & ep_futures!=. & ep_ers!=.
    collapse (count) n=realized_price ///
        (mean) mse_spot=sq_err_spot mse_futures=sq_err_futures mse_ers=sq_err_ers, ///
        by(season cropindex)
    gen rmse_spot = sqrt(mse_spot)
    gen rmse_futures = sqrt(mse_futures)
    gen rmse_ers = sqrt(mse_ers)
    export delimited using "`outfolder'rmse_by_crop_season.csv", replace
restore
