#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
export LUC_ROOT="${LUC_ROOT:-$(cd .. && pwd)/}"
PYTHON="${PYTHON:-$HOME/.pyenv/versions/3.14.0/bin/python3}"
if [ ! -x "$PYTHON" ]; then
    PYTHON="$(command -v python3)"
fi

"$PYTHON" 1_nass_quickstats.py
"$PYTHON" 2_cdl_download.py
"$PYTHON" 3_weather_download.py
"$PYTHON" 4_cdl_grids.py
Rscript 5_spatial_merge.r
"$PYTHON" 6_planting_season.py
for st in 1 5 6 8 13 16 17 18 19 20 21 22 24 26 27 28 29 30 31 34 36 37 38 39 40 41 42 45 46 47 48 49 53 55 56; do
    "$PYTHON" 7_weather.py "$st"
done
"$PYTHON" 8_nass_extract.py
"$PYTHON" 9_cdl_crop_areas.py
"$PYTHON" 11_fred_cpi.py
"$PYTHON" 11_nass_rents.py
"$PYTHON" 11_spot_prices.py

stata-se -b do 10_nass_process.do
"$PYTHON" 11_ers_costs.py
stata-se -b do 12_expected_prices.do
stata-se -b do 14_yield_regressions.do
stata-se -b do 15_expected_returns.do
stata-se -b do 16_tables_figures1.do
stata-se -b do 17_choice_data_prep.do
stata-se -b do 18_indices.do
stata-se -b do 19_binary_choices.do
stata-se -b do 20_smoothing_weights.do

# Optional nonpublic footnote comparison. Comment out these two lines to skip
# output_nonpublic while leaving the public main pipeline unchanged.
"$PYTHON" 11_ers_price_forecasts.py
stata-se -b do 13_nonpublic_price_comparison.do
