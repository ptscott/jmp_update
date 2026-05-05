This folder is the updated working copy for P.T. Scott's project "Dynamic Discrete Choice Estimation of Agricultural Land Use."

The old `code_revision` folder is intentionally not modified. Scripts here write cleaned/intermediate data under `data/`; Stata temporary files are redirected to `data/tmp/` by `project_paths.do`. Main public-pipeline outputs are written to `output_main/`; nonpublic forecast-comparison outputs are written to `output_nonpublic/`.

## Workflow

The active numbered pipeline is:

1. `1_nass_quickstats.py` - download county-level NASS QuickStats data by state.
2. `2_cdl_download.py` - download CDL rasters, preferring 30m files.
3. `3_weather_download.py` - download the private Columbia weather archive and grid crosswalks.
4. `4_cdl_grids.py` - generate CDL sampling grids.
5. `5_spatial_merge.r` - merge grids, counties, protected areas, CDL, and topography.
6. `6_planting_season.py` - classify counties as winter/summer planting.
7. `7_weather.py` - aggregate weather to county/growing-season panels.
8. `8_nass_extract.py` - extract relevant records from the bulk QuickStats crops file.
9. `9_cdl_crop_areas.py` - extract CDL code metadata by year.
10. `10_nass_process.do` - clean NASS area, yield, and price-received data.
11. `11_ers_costs.py` - download current public ERS commodity cost-and-return workbooks.
11. `11_ers_price_forecasts.py` - download and clean ERS Season-Average Price Forecasts.
11. `11_fred_cpi.py` - refresh CPI from FRED while preserving the old raw file.
11. `11_nass_rents.py` - refresh public NASS pasture cash rent files.
11. `11_spot_prices.py` - refresh public IndexMundi spot price files.
12. `12_expected_prices.do` - clean spot/futures prices and forecast prices received.
13. `13_nonpublic_price_comparison.do` - optional footnote comparison of spot-, futures-, and ERS-based forecasts.
14. `14_yield_regressions.do` - estimate and impute expected yields.
14. `14_yield_impute.py` - sparse imputation helper called by `14_yield_regressions.do`.
15. `15_expected_returns.do` - build expected return measures.
16. `16_tables_figures1.do` - descriptive yield figures/tables.
17. `17_choice_data_prep.do` - prepare multinomial choice data.
18. `18_indices.do` - construct price indices and caloric yields.
19. `19_binary_choices.do` - construct binary choice panels.
20. `20_smoothing_weights.do` - create county smoothing weights.

## Running

Prefer the Makefile:

```bash
cd /Users/paul/Dropbox/land_use_change/code_final
make check
make prices
make final-data
```

`make final-data` runs the full workflow. Individual groups include `downloads`, `spatial`, `weather-data`, `nass-data`, `costs`, `prices`, `returns`, and `choices`.

The default `make all` target runs `final-data` and then the optional `nonpublic-forecast-comparison` target. To replicate only the public main pipeline, comment out `nonpublic-forecast-comparison` on the `all:` line in the Makefile; this only skips files under `output_nonpublic/`.

For a simple sequential shell run:

```bash
./0_run_all.sh
```

## Notes

- Paths are centralized in `paths.py` and `project_paths.do`. Stata can override with `global LUC_ROOT "/path/to/land_use_change/"` before running a script.
- The workflow stays at 30m CDL resolution. For 2024+ CDL, where native NASS data are 10m, `2_cdl_download.py` checks for the public 30m resampled files first.
- The main pipeline now uses public spot-price forecast files as `expected_prices_<season>.dta`. Futures- and ERS-based versions are retained as `.fut.dta` and `.ers.dta` only for the optional nonpublic comparison.
- NASS crops bulk data, CPI, pasture rents, and spot prices are refreshed from public sources. Legacy raw files are preserved in source-specific snapshot folders before replacement.
- ERS commodity costs are refreshed from the public Commodity Costs and Returns XLSX files into `data/raw/costs_ers_public/`. The old hand-assembled files in `data/raw/costs_ers/` are not overwritten, and the first refresh also preserves a copy in `data/raw/costs_ers_manual_snapshot/`.
- ERS Season-Average Price Forecasts are aligned to what farmers could have known during planting season: spring uses forecasts dated by March 31 of the crop year; fall uses forecasts dated by September 30 of the prior year; December uses forecasts dated by December 31 of the prior year.
- The old Columbia/Dropbox weather archive ends in 2019. Yield regressions remain capped at 2019 unless this source is replaced.
- `DROPBOX_ACCESS_TOKEN` is required only to refresh the private weather archive.
