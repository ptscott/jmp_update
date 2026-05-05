import io

import pandas as pd
import requests

from download_common import STATES
from paths import NASS_START_YEAR, RAW_DIR

API_KEY = "A94CCCA1-3080-303A-B3EF-5E5590AD21EE"

COMMODITIES = [
    "SOYBEANS",
    "SORGHUM",
    "BARLEY",
    "CORN",
    "OATS",
    "WHEAT",
    "COTTON",
    "RICE",
]
VARIABLES = ["AREA PLANTED", "AREA HARVESTED", "YIELD", "PRODUCTION"]

concat_args = {}
if int(pd.__version__.split(".")[1]) >= 23:
    concat_args["sort"] = False


def get_nass_url(commodity, variable, state):
    url = "http://quickstats.nass.usda.gov/api/api_GET/?"
    url += f"key={API_KEY}&"
    url += "source_desc=SURVEY&"
    url += f"commodity_desc={commodity}&"
    url += f"statisticcat_desc={variable}&"
    url += f"state_alpha={state}&"
    url += "agg_level_desc=COUNTY&"
    url += f"year__GE={NASS_START_YEAR}&"
    url += "format=csv"
    return url


def classify_commodity(df):
    df["commodity"] = ""

    df.loc[df.commodity_desc == "OATS", "commodity"] = "Oats"
    df.loc[df.commodity_desc == "BARLEY", "commodity"] = "Barley"
    df.loc[df.commodity_desc == "SOYBEANS", "commodity"] = "Soybeans"
    df.loc[df.commodity_desc == "RICE", "commodity"] = "Rice"

    df.loc[(df.commodity_desc == "WHEAT") & (df.class_desc == "WINTER"), "commodity"] = "Wheat Winter All"
    df.loc[(df.commodity_desc == "WHEAT") & (df.class_desc == "SPRING, DURUM"), "commodity"] = "Wheat Durum"
    df.loc[(df.commodity_desc == "WHEAT") & (df.class_desc == "SPRING, (EXCL DURUM)"), "commodity"] = "Wheat Other Spring"
    df.loc[(df.commodity_desc == "WHEAT") & (df.class_desc == "ALL CLASSES"), "commodity"] = "Wheat All"

    df.loc[(df.commodity_desc == "CORN") & (df.util_practice_desc == "GRAIN"), "commodity"] = "Corn For Grain"
    df.loc[(df.commodity_desc == "CORN") & (df.util_practice_desc == "SILAGE"), "commodity"] = "Corn For Silage"
    df.loc[(df.commodity_desc == "CORN") & (df.util_practice_desc == "FORAGE"), "commodity"] = "Corn For Forage"
    df.loc[(df.commodity_desc == "CORN") & (df.util_practice_desc == "ALL UTILIZATION PRACTICES"), "commodity"] = "Corn All"

    df.loc[(df.commodity_desc == "SORGHUM") & (df.util_practice_desc == "GRAIN"), "commodity"] = "Sorghum For Grain"
    df.loc[(df.commodity_desc == "SORGHUM") & (df.util_practice_desc == "SILAGE"), "commodity"] = "Sorghum For Silage"
    df.loc[(df.commodity_desc == "SORGHUM") & (df.util_practice_desc == "ALL UTILIZATION PRACTICES"), "commodity"] = "Sorghum All"

    df.loc[(df.commodity_desc == "HAY") & (df.class_desc == "ALFALFA"), "commodity"] = "Hay Alfalfa (Dry)"
    df.loc[(df.commodity_desc == "HAY") & (df.class_desc == "(EXCL ALFALFA)"), "commodity"] = "Hay Other (Dry)"
    df.loc[(df.commodity_desc == "HAY") & (df.class_desc == "ALL CLASSES"), "commodity"] = "Hay All (Dry)"

    df.loc[(df.commodity_desc == "COTTON") & (df.class_desc == "UPLAND"), "commodity"] = "Cotton Upland"
    df.loc[(df.commodity_desc == "COTTON") & (df.class_desc == "PIMA"), "commodity"] = "Cotton Pima"
    df.loc[(df.commodity_desc == "COTTON") & (df.class_desc == "ALL CLASSES"), "commodity"] = "Cotton All"
    return df


def clean_state_data(dfs):
    df = pd.concat(dfs, **concat_args).reset_index(drop=True)
    df = df[
        [
            "commodity_desc",
            "class_desc",
            "util_practice_desc",
            "statisticcat_desc",
            "unit_desc",
            "state_fips_code",
            "state_alpha",
            "state_name",
            "county_code",
            "county_name",
            "year",
            "Value",
        ]
    ]

    df.Value = pd.to_numeric(df.Value.map(str).str.replace(",", ""), errors="coerce")
    df = classify_commodity(df)

    stat_dict = {
        "AREA PLANTED": "Planted All Purposes",
        "AREA HARVESTED": "Harvested",
        "YIELD": "Yield",
        "PRODUCTION": "Production",
    }
    unit_dict = {
        "ACRES": "acres",
        "BU": "bushel",
        "TONS": "tons",
        "BU / ACRE": "bushel",
        "TONS / ACRE": "tons",
    }

    df["variable"] = df.statisticcat_desc.map(stat_dict)
    df = df[df.unit_desc.isin(unit_dict)]
    df["unit"] = df.unit_desc.map(unit_dict)

    assert len(df[df.commodity == ""]) == 0

    df = df[(df.commodity != "") & (~df.Value.isna())].drop_duplicates()
    idx = ["commodity", "state_fips_code", "state_name", "county_code", "county_name", "year"]
    df_wide = df.pivot_table(index=idx, columns="variable", values="Value", aggfunc=sum).reset_index()
    df_wide_units = df.pivot_table(index=idx, columns="variable", values="unit", aggfunc=lambda x: list(map(str, x))[0]).reset_index()
    cols = ["Harvested", "Planted All Purposes", "Production", "Yield"]
    df_wide_units = df_wide_units.rename({c: c + "_unit" for c in cols}, axis=1)
    return df_wide.merge(df_wide_units, on=idx)


def main():
    nass_dir = RAW_DIR / "nass"
    nass_dir.mkdir(parents=True, exist_ok=True)

    for state in STATES:
        dfs = []
        invalid_queries = []

        for commodity in COMMODITIES:
            for variable in VARIABLES:
                try:
                    data = requests.get(get_nass_url(commodity, variable, state), timeout=120)
                    data.raise_for_status()
                    dfs.append(pd.read_csv(io.StringIO(data.text), thousands=",", delimiter=",", engine="python", on_bad_lines="skip"))
                except Exception:
                    invalid_queries.append((commodity, variable, state))

        print(state, "had", len(invalid_queries), "invalid queries")
        if not dfs:
            continue

        df_wide = clean_state_data(dfs)
        assert df_wide.state_fips_code.nunique() == 1
        state_fips = int(df_wide.state_fips_code.unique()[0])
        df_wide.to_csv(nass_dir / f"{state_fips}.csv", index=False)


if __name__ == "__main__":
    main()
