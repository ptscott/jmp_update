SHELL := /bin/bash

ROOT := $(abspath ..)/
export LUC_ROOT := $(ROOT)

PYTHON ?= $(shell if [ -x "$(HOME)/.pyenv/versions/3.14.0/bin/python3" ]; then echo "$(HOME)/.pyenv/versions/3.14.0/bin/python3"; else command -v python3; fi)
R ?= Rscript
STATA ?= stata-se

DATA := $(ROOT)data
TMP := $(DATA)/tmp/workflow
STATE_FIPS := 1 5 6 8 13 16 17 18 19 20 21 22 24 26 27 28 29 30 31 34 36 37 38 39 40 41 42 45 46 47 48 49 53 55 56

.PHONY: all downloads spatial weather-data nass-data costs cpi rents spot-prices prices returns choices final-data nonpublic-forecast-comparison clean-stamps check

# Comment out the nonpublic-forecast-comparison dependency below to replicate
# only the public main pipeline. That optional target writes only to
# ../output_nonpublic.
all: final-data nonpublic-forecast-comparison

downloads: $(TMP)/1_nass_quickstats.stamp $(TMP)/2_cdl_download.stamp $(TMP)/3_weather_download.stamp $(TMP)/11_fred_cpi.stamp $(TMP)/11_nass_rents.stamp $(TMP)/11_spot_prices.stamp

spatial: $(TMP)/4_cdl_grids.stamp $(TMP)/5_spatial_merge.stamp

weather-data: $(TMP)/6_planting_season.stamp $(TMP)/7_weather.stamp

nass-data: $(TMP)/8_nass_extract.stamp $(TMP)/9_cdl_crop_areas.stamp $(TMP)/10_nass_process.stamp

costs: $(TMP)/11_ers_costs.stamp

cpi: $(TMP)/11_fred_cpi.stamp

rents: $(TMP)/11_nass_rents.stamp

spot-prices: $(TMP)/11_spot_prices.stamp

prices: $(TMP)/12_expected_prices.stamp

nonpublic-forecast-comparison: $(TMP)/13_nonpublic_price_comparison.stamp

returns: $(TMP)/14_yield_regressions.stamp $(TMP)/15_expected_returns.stamp

choices: $(TMP)/17_choice_data_prep.stamp $(TMP)/18_indices.stamp $(TMP)/19_binary_choices.stamp

final-data: downloads spatial weather-data nass-data prices returns $(TMP)/16_tables_figures1.stamp choices $(TMP)/20_smoothing_weights.stamp

$(TMP):
	mkdir -p $@

$(TMP)/1_nass_quickstats.stamp: 1_nass_quickstats.py download_common.py paths.py | $(TMP)
	$(PYTHON) 1_nass_quickstats.py
	touch $@

$(TMP)/2_cdl_download.stamp: 2_cdl_download.py download_common.py paths.py | $(TMP)
	$(PYTHON) 2_cdl_download.py
	touch $@

$(TMP)/3_weather_download.stamp: 3_weather_download.py download_common.py paths.py | $(TMP)
	$(PYTHON) 3_weather_download.py
	touch $@

$(TMP)/4_cdl_grids.stamp: 4_cdl_grids.py paths.py $(TMP)/2_cdl_download.stamp | $(TMP)
	$(PYTHON) 4_cdl_grids.py
	touch $@

$(TMP)/5_spatial_merge.stamp: 5_spatial_merge.r $(TMP)/4_cdl_grids.stamp | $(TMP)
	$(R) 5_spatial_merge.r
	touch $@

$(TMP)/6_planting_season.stamp: 6_planting_season.py paths.py $(TMP)/5_spatial_merge.stamp | $(TMP)
	$(PYTHON) 6_planting_season.py
	touch $@

$(TMP)/7_weather.stamp: 7_weather.py paths.py $(TMP)/3_weather_download.stamp | $(TMP)
	for st in $(STATE_FIPS); do $(PYTHON) 7_weather.py $$st; done
	touch $@

$(TMP)/8_nass_extract.stamp: 8_nass_extract.py paths.py | $(TMP)
	$(PYTHON) 8_nass_extract.py
	touch $@

$(TMP)/9_cdl_crop_areas.stamp: 9_cdl_crop_areas.py paths.py $(TMP)/2_cdl_download.stamp | $(TMP)
	$(PYTHON) 9_cdl_crop_areas.py
	touch $@

$(TMP)/10_nass_process.stamp: 10_nass_process.do project_paths.do classifyNassCrops.2.do $(TMP)/8_nass_extract.stamp | $(TMP)
	$(STATA) -b do 10_nass_process.do
	touch $@

$(TMP)/11_ers_price_forecasts.stamp: 11_ers_price_forecasts.py paths.py | $(TMP)
	$(PYTHON) 11_ers_price_forecasts.py
	touch $@

$(TMP)/11_fred_cpi.stamp: 11_fred_cpi.py paths.py | $(TMP)
	$(PYTHON) 11_fred_cpi.py
	touch $@

$(TMP)/11_nass_rents.stamp: 11_nass_rents.py paths.py | $(TMP)
	$(PYTHON) 11_nass_rents.py
	touch $@

$(TMP)/11_spot_prices.stamp: 11_spot_prices.py paths.py | $(TMP)
	$(PYTHON) 11_spot_prices.py
	touch $@

$(TMP)/11_ers_costs.stamp: 11_ers_costs.py paths.py | $(TMP)
	$(PYTHON) 11_ers_costs.py
	touch $@

$(TMP)/12_expected_prices.stamp: 12_expected_prices.do project_paths.do $(TMP)/10_nass_process.stamp $(TMP)/11_fred_cpi.stamp $(TMP)/11_spot_prices.stamp | $(TMP)
	$(STATA) -b do 12_expected_prices.do
	touch $@

$(TMP)/13_nonpublic_price_comparison.stamp: 13_nonpublic_price_comparison.do project_paths.do $(TMP)/11_ers_price_forecasts.stamp $(TMP)/12_expected_prices.stamp | $(TMP)
	$(STATA) -b do 13_nonpublic_price_comparison.do
	touch $@

$(TMP)/14_yield_regressions.stamp: 14_yield_regressions.do 14_yield_impute.py project_paths.do yield_conversions.do $(TMP)/6_planting_season.stamp $(TMP)/7_weather.stamp $(TMP)/10_nass_process.stamp | $(TMP)
	$(STATA) -b do 14_yield_regressions.do
	touch $@

$(TMP)/15_expected_returns.stamp: 15_expected_returns.do project_paths.do $(TMP)/11_ers_costs.stamp $(TMP)/11_fred_cpi.stamp $(TMP)/11_nass_rents.stamp $(TMP)/12_expected_prices.stamp $(TMP)/14_yield_regressions.stamp | $(TMP)
	$(STATA) -b do 15_expected_returns.do
	touch $@

$(TMP)/16_tables_figures1.stamp: 16_tables_figures1.do project_paths.do yield_conversions.do $(TMP)/14_yield_regressions.stamp | $(TMP)
	$(STATA) -b do 16_tables_figures1.do
	touch $@

$(TMP)/17_choice_data_prep.stamp: 17_choice_data_prep.do project_paths.do classifyCropscape.do $(TMP)/5_spatial_merge.stamp $(TMP)/15_expected_returns.stamp | $(TMP)
	$(STATA) -b do 17_choice_data_prep.do
	touch $@

$(TMP)/18_indices.stamp: 18_indices.do project_paths.do $(TMP)/15_expected_returns.stamp | $(TMP)
	$(STATA) -b do 18_indices.do
	touch $@

$(TMP)/19_binary_choices.stamp: 19_binary_choices.do project_paths.do $(TMP)/17_choice_data_prep.stamp $(TMP)/18_indices.stamp | $(TMP)
	$(STATA) -b do 19_binary_choices.do
	touch $@

$(TMP)/20_smoothing_weights.stamp: 20_smoothing_weights.do project_paths.do make_smoothing_weights.do $(TMP)/14_yield_regressions.stamp | $(TMP)
	$(STATA) -b do 20_smoothing_weights.do
	touch $@

check:
	$(PYTHON) -m py_compile download_common.py paths.py 1_nass_quickstats.py 2_cdl_download.py 3_weather_download.py 4_cdl_grids.py 6_planting_season.py 7_weather.py 8_nass_extract.py 9_cdl_crop_areas.py 11_ers_costs.py 11_ers_price_forecasts.py 11_fred_cpi.py 11_nass_rents.py 11_spot_prices.py 14_yield_impute.py
	bash -n 0_run_all.sh *.sbatch
	$(STATA) -b do 13_nonpublic_price_comparison.do

clean-stamps:
	rm -rf $(TMP)
