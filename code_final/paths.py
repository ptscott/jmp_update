from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = PROJECT_ROOT / "data"
CODE_DIR = PROJECT_ROOT / "code_final"
RESULTS_DIR = PROJECT_ROOT / "results"
OUTPUT_MAIN_DIR = PROJECT_ROOT / "output_main"
OUTPUT_NONPUBLIC_DIR = PROJECT_ROOT / "output_nonpublic"

RAW_DIR = DATA_DIR / "raw"
PROCESSED_DIR = DATA_DIR / "processed"
READY_DIR = DATA_DIR / "ready"
FINISHED_DIR = DATA_DIR / "data_finished"
RETURNS_DIR = DATA_DIR / "returns"
COSTS_ERS_PUBLIC_DIR = RAW_DIR / "costs_ers_public"
COSTS_ERS_LEGACY_DIR = RAW_DIR / "costs_ers"

# Latest availability checked against USDA NASS pages on 2026-04-27.
# The 2025 CDL was released 2026-02-27; 2024+ are available as 10m
# rasters and as 30m resampled downloads for consistency with prior years.
CDL_START_YEAR = 1997
CDL_END_YEAR = 2025
CDL_FULL_COVERAGE_START_YEAR = 2008

# Quick Stats annual crop data are available in the public crops bulk file.
NASS_START_YEAR = 1950
ANALYSIS_START_YEAR = 1997
ANALYSIS_END_YEAR = 2025

# The Dropbox weather archive used by the old pipeline ended in 2019.
# Keep this explicit until weather is replaced with a public daily source.
WEATHER_START_YEAR = 1951
WEATHER_END_YEAR = 2019
