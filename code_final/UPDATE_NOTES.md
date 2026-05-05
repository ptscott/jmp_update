# Data Update Notes

Last touched: 2026-04-27.

## What Was Copied

The numbered data-preparation pipeline from `code_revision` was copied into `code_final`, along with helper files required by those scripts. It has since been reorganized into the active workflow:

- `1_nass_quickstats.py`
- `2_cdl_download.py`
- `3_weather_download.py`
- `4_cdl_grids.py`
- `5_spatial_merge.r`
- `6_planting_season.py`
- `7_weather.py`
- `8_nass_extract.py`
- `9_cdl_crop_areas.py`
- `10_nass_process.do`
- `11_ers_costs.py`
- `11_ers_price_forecasts.py`
- `11_fred_cpi.py`
- `11_nass_rents.py`
- `11_spot_prices.py`
- `12_expected_prices.do`
- `13_nonpublic_price_comparison.do`
- `14_yield_regressions.do`
- `14_yield_impute.py`
- `15_expected_returns.do`
- `16_tables_figures1.do`
- `17_choice_data_prep.do`
- `18_indices.do`
- `19_binary_choices.do`
- `20_smoothing_weights.do`
- `classifyNassCrops.2.do`, `classifyCropscape.do`, `yield_conversions.do`, `make_smoothing_weights.do`, `calc_recall.do`

The old numbering gaps have been eliminated in `code_final`; a few `11_*` source-specific refreshers share the same stage because they all update raw public inputs.

## Main Updates

- Added `paths.py` and `project_paths.do` so scripts run from `code_final` and no longer point back to `code_revision` or Windows `D:/Dropbox` paths.
- `project_paths.do` changes Stata's working directory to `data/tmp/` so temporary `temp.dta`-style files are written under `data`, not `code_final`; it also routes main outputs to `output_main/` and optional nonpublic comparison outputs to `output_nonpublic/`.
- Split the old monolithic `1_data_scraping.py` into source-specific download scripts: NASS QuickStats, CDL, and weather.
- Added a Makefile workflow with stage targets and dependency stamps under `data/tmp/workflow/`.
- Updated `8_nass_extract.py` to download the current public NASS crops bulk file from the official NASS datasets page, preserve the previous bulk file under `data/raw/crop_totals/legacy_snapshot/`, and strip NUL characters while extracting the Stata input text files.
- Added `11_fred_cpi.py`, `11_nass_rents.py`, and `11_spot_prices.py` to refresh CPI, NASS pasture cash rents, and IndexMundi spot prices while preserving legacy raw files.
- Added `11_ers_costs.py` to download the current public ERS Commodity Costs and Returns XLSX files into `data/raw/costs_ers_public/`. The existing hand-assembled files in `data/raw/costs_ers/` are preserved, and a one-time snapshot is stored in `data/raw/costs_ers_manual_snapshot/`.
- Added ERS Season-Average Price Forecasts as a public national forecast input. The ERS forecast used for each crop-year-season is the latest forecast with `model_forecast_date` no later than the relevant planting-season cutoff.
- Switched the main expected-price files, `expected_prices_<season>.dta`, to public spot-price forecasts. Futures- and ERS-based versions remain available as `.fut.dta` and `.ers.dta` for diagnostics.
- Added year settings for an intended update through 2025 where source data support it.
- Updated CDL download settings to check for 1997-2025, preferring the NASS 30m resampled CDL files for recent years.
- Made the CDL/weather download scripts skip existing raw folders rather than deleting them.
- Removed hard-coded Dropbox weather tokens from the copied code. Weather refresh now requires `DROPBOX_ACCESS_TOKEN`.
- Kept the yield-regression estimation cap at 2019 because the old private weather archive ends in 2019.
- Added `14_yield_impute.py` to replace a very slow wide Stata weighted-imputation loop with the equivalent sparse matrix calculation.
- Added `13_nonpublic_price_comparison.do` to compare spot-, futures-, and ERS-based expected-price forecasts. This optional script writes only to `output_nonpublic/`, so it can be removed from `make all` without affecting the replicated main results in `output_main/`.

## Smoke Tests Run

- `python3 -m py_compile` passed for all updated Python scripts.
- `python3 code_final/8_nass_extract.py` completed successfully and wrote refreshed extracted text files from:
  - `data/raw/crop_totals/qs.crops_20260425.txt.gz`
- `stata-se -b do 10_nass_process.do` completed successfully and refreshed:
  - `data/processed/nass_planted_by_state.dta`
  - `data/processed/preceived.dta`
  - `data/processed/yields.dta`
  - `data/processed/area.dta`
- `python3 code_final/11_fred_cpi.py` completed successfully and refreshed:
  - `data/raw/cpi.csv`
  - `data/raw/cpi_fred_raw.csv`
- `python3 code_final/11_nass_rents.py` completed successfully and refreshed:
  - `data/raw/rents/pasture_counties.csv`
  - `data/raw/rents/pasture_states.csv`
- `python3 code_final/11_spot_prices.py` completed successfully and refreshed:
  - `data/raw/spot/{corn,beans,wheat,riz,cotton,sorghum}.csv`
  - `data/raw/spot/manifest.csv`
- `python3 code_final/11_ers_price_forecasts.py` completed successfully with network approval and wrote:
  - `data/raw/ers_price_forecasts/outputfc.csv`
  - `data/returns/ers_price_forecasts_clean.csv`
- `python3 code_final/11_ers_costs.py` completed successfully with network approval and wrote:
  - `data/raw/costs_ers_public/*CostReturn.xlsx`
  - `data/raw/costs_ers_public/CostProductionForecasts.xlsx`
  - `data/raw/costs_ers_public/manifest.csv`
  - `data/raw/costs_ers_public/manual_public_comparison.csv`
  - `data/raw/costs_ers_manual_snapshot/*CostReturn.xlsx`
- `stata-se -b do 12_expected_prices.do` completed successfully and refreshed the `data/returns/expected_prices*` files, including:
  - `data/returns/expected_prices_spring.ers.dta`
  - `data/returns/expected_prices_fall.ers.dta`
  - `data/returns/expected_prices_dec.ers.dta`
- `stata-se -b do 14_yield_regressions.do` completed successfully and refreshed `data/ready/expected_yields.dta` through 2025.
- `stata-se -b do 15_expected_returns.do` completed successfully and refreshed `data/ready/expected_returns.b*.dta` through 2024.
- `stata-se -b do 13_nonpublic_price_comparison.do` completed successfully and wrote:
  - `output_nonpublic/price_forecast_comparison_panel.{dta,csv}`
  - `output_nonpublic/rmse_spot.txt`
  - `output_nonpublic/rmse_futures.txt`
  - `output_nonpublic/rmse_ers.txt`
  - `output_nonpublic/r2_futures_spot.txt`
  - `output_nonpublic/rmse_by_crop_season.csv`

## Current Source Limits

- The raw futures files currently end at 2024 contract columns and June 2023 trading dates.
- Public spot-price files now run through March 2026 for corn, soybeans, wheat, rice, and cotton. Sorghum remains limited by IndexMundi availability through August 2020, but the main spot forecast model maps sorghum to corn prices.
- CPI now runs through the latest available FRED observations.
- Public NASS pasture rent files now run through 2025.
- NASS processed yields, area, and prices received now run through 2025.
- ERS historical Commodity Costs and Returns currently run through 2024. ERS posts separate cost-of-production forecasts for 2025F-2026F; those are downloaded for reference but are not mixed into the regional historical cost series.
- ERS SAP forecasts currently cover corn, soybeans, wheat, and upland cotton. The code maps wheat forecasts to winter/durum/other spring wheat crop indexes and cotton to upland cotton only.
- The current public bulk QuickStats crops file is `data/raw/crop_totals/qs.crops_20260425.txt.gz`; the old `qs.crops_20230616.txt` file is preserved under `data/raw/crop_totals/legacy_snapshot/`.
- The old weather archive ends in 2019. Extending yield regressions beyond 2019 requires replacing that weather input with a public daily source.

## Structure Issues To Revisit

- The pipeline has mixed language dependencies. The Makefile now makes the order explicit, but a Snakemake-style workflow may still be useful if reruns become frequent.
- CDL changed from 30m to 10m in 2024, with 30m resampled downloads available. The current update preserves 30m consistency, but downstream raster assumptions should be checked before using 2024-2025 CDL in estimation.
