* Shared path/year settings for code_final.
* Override before running with: global LUC_ROOT "/path/to/land_use_change/"

if "${LUC_ROOT}" == "" {
    global LUC_ROOT "/Users/paul/Dropbox/land_use_change/"
}
if "${LUC_PYTHON}" == "" {
    global LUC_PYTHON "/Users/paul/.pyenv/versions/3.14.0/bin/python3"
}

global LUC_CODE_FINAL "${LUC_ROOT}code_final/"
global LUC_DATA       "${LUC_ROOT}data/"
global LUC_RAW        "${LUC_DATA}raw/"
global LUC_PROCESSED  "${LUC_DATA}processed/"
global LUC_READY      "${LUC_DATA}ready/"
global LUC_COSTS_ERS  "${LUC_RAW}costs_ers_public/"
global LUC_COSTS_ERS_LEGACY "${LUC_RAW}costs_ers/"
global LUC_OUTPUT_MAIN      "${LUC_ROOT}output_main/"
global LUC_OUTPUT_NONPUBLIC "${LUC_ROOT}output_nonpublic/"
global LUC_FINISHED   "${LUC_OUTPUT_MAIN}"
global LUC_RETURNS    "${LUC_DATA}returns/"
global LUC_RESULTS    "${LUC_OUTPUT_MAIN}"
global LUC_TMP        "${LUC_DATA}tmp/"

capture mkdir "${LUC_OUTPUT_MAIN}"
capture mkdir "${LUC_OUTPUT_NONPUBLIC}"
capture mkdir "${LUC_TMP}"
cd "${LUC_TMP}"

* Latest availability checked against USDA NASS pages on 2026-04-27.
global LUC_ANALYSIS_START_YEAR 1997
global LUC_ANALYSIS_END_YEAR   2025
global LUC_WEATHER_END_YEAR    2019
global LUC_COST_END_YEAR       2024
