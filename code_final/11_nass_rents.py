import shutil

import pandas as pd
import requests

from paths import RAW_DIR

API_KEY = "A94CCCA1-3080-303A-B3EF-5E5590AD21EE"
QUICKSTATS_API = "https://quickstats.nass.usda.gov/api/api_GET/"

PASTURE_RENT_SHORT_DESC = "RENT, CASH, PASTURELAND - EXPENSE, MEASURED IN $ / ACRE"


def quickstats(params):
    query = {
        "key": API_KEY,
        "source_desc": "SURVEY",
        "sector_desc": "ECONOMICS",
        "group_desc": "EXPENSES",
        "commodity_desc": "RENT",
        "statisticcat_desc": "EXPENSE",
        "short_desc": PASTURE_RENT_SHORT_DESC,
        "format": "JSON",
        **params,
    }
    response = requests.get(QUICKSTATS_API, params=query, timeout=120)
    response.raise_for_status()
    payload = response.json()
    return pd.DataFrame(payload.get("data", []))


def preserve_existing(path, snapshot_dir):
    if path.exists():
        snapshot_dir.mkdir(parents=True, exist_ok=True)
        snapshot_path = snapshot_dir / path.name
        if not snapshot_path.exists():
            shutil.copy2(path, snapshot_path)


def clean_value(series):
    return pd.to_numeric(series.astype(str).str.replace(",", "", regex=False), errors="coerce")


def main():
    rents_dir = RAW_DIR / "rents"
    snapshot_dir = rents_dir / "legacy_snapshot"
    rents_dir.mkdir(parents=True, exist_ok=True)

    county_path = rents_dir / "pasture_counties.csv"
    state_path = rents_dir / "pasture_states.csv"
    preserve_existing(county_path, snapshot_dir)
    preserve_existing(state_path, snapshot_dir)

    county = quickstats({"agg_level_desc": "COUNTY"})
    if county.empty:
        raise RuntimeError("QuickStats returned no county pasture rent rows.")
    county_out = pd.DataFrame(
        {
            "Year": pd.to_numeric(county["year"], errors="coerce").astype("Int64"),
            "State": county["state_name"],
            "State ANSI": pd.to_numeric(county["state_ansi"], errors="coerce").astype("Int64"),
            "County": county["county_name"],
            "County ANSI": pd.to_numeric(county["county_ansi"], errors="coerce").astype("Int64"),
            "RentCashPasturelandExpenseMeasur": clean_value(county["Value"]),
        }
    )
    county_out = county_out.sort_values(["Year", "State ANSI", "County ANSI"], na_position="last")
    county_out.to_csv(county_path, index=False)

    state = quickstats({"agg_level_desc": "STATE"})
    if state.empty:
        raise RuntimeError("QuickStats returned no state pasture rent rows.")
    state_out = pd.DataFrame(
        {
            "Year": pd.to_numeric(state["year"], errors="coerce").astype("Int64"),
            "State": state["state_name"],
            "State ANSI": pd.to_numeric(state["state_ansi"], errors="coerce").astype("Int64"),
            "Value": clean_value(state["Value"]),
        }
    )
    state_out = state_out.sort_values(["Year", "State ANSI"])
    state_out.to_csv(state_path, index=False)

    print(f"Wrote {county_path} with years {county_out['Year'].min()}-{county_out['Year'].max()}")
    print(f"Wrote {state_path} with years {state_out['Year'].min()}-{state_out['Year'].max()}")


if __name__ == "__main__":
    main()
