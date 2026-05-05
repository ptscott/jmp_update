import re
from urllib.parse import urljoin

import pandas as pd
import requests

from paths import RAW_DIR, RETURNS_DIR

ERS_PAGE = "https://ers.usda.gov/data-products/season-average-price-forecasts"


def find_output_forecast_url():
    response = requests.get(ERS_PAGE, timeout=120)
    response.raise_for_status()
    matches = re.findall(r'href="([^"]*output-forecast-csv-file\.csv[^"]*)"', response.text)
    if not matches:
        raise RuntimeError("Could not find ERS output forecast CSV link.")
    return urljoin(ERS_PAGE, matches[0].replace("&amp;", "&"))


def convert_to_tonne(row):
    price = row["mya_price_model_forecast"]
    if pd.isna(price):
        return pd.NA
    commodity = row["commodity"]
    if commodity in {"Corn", "Soybeans", "Wheat"}:
        bushel_pounds = {"Corn": 56, "Soybeans": 60, "Wheat": 60}[commodity]
        return price / bushel_pounds * 2204.623
    if commodity == "Cotton":
        return price * 2204.623
    return pd.NA


def main():
    raw_dir = RAW_DIR / "ers_price_forecasts"
    raw_dir.mkdir(parents=True, exist_ok=True)
    RETURNS_DIR.mkdir(parents=True, exist_ok=True)

    url = find_output_forecast_url()
    raw_path = raw_dir / "outputfc.csv"
    print(f"Downloading {url}")
    response = requests.get(url, timeout=120)
    response.raise_for_status()
    raw_path.write_bytes(response.content)

    df = pd.read_csv(raw_path, na_values=["NA", ""])
    df.columns = [c.strip().lower() for c in df.columns]

    keep = [
        "model_forecast_date",
        "commodity",
        "futures_model_type",
        "futures_exchange",
        "marketing_year",
        "mya_price_model_forecast",
        "mya_price_wasde_forecast",
        "wasde_forecast_date",
        "actual_mya_price",
        "price_unit",
    ]
    df = df[[c for c in keep if c in df.columns]].copy()
    df["model_forecast_date"] = pd.to_datetime(df["model_forecast_date"], errors="coerce")
    df["wasde_forecast_date"] = pd.to_datetime(df["wasde_forecast_date"], errors="coerce")
    df["marketing_year"] = pd.to_numeric(df["marketing_year"], errors="coerce").astype("Int64")
    df["mya_price_model_forecast"] = pd.to_numeric(df["mya_price_model_forecast"], errors="coerce")
    df["mya_price_wasde_forecast"] = pd.to_numeric(df["mya_price_wasde_forecast"], errors="coerce")
    df["actual_mya_price"] = pd.to_numeric(df["actual_mya_price"], errors="coerce")

    df = df[df["commodity"].isin(["Corn", "Soybeans", "Wheat", "Cotton"])]
    df = df[df["marketing_year"].notna() & df["model_forecast_date"].notna()]

    # Keep the broad/current model where duplicates exist. ERS added an
    # aggregate wheat model; it is preferable to a single wheat contract.
    df["model_rank"] = 2
    df.loc[df["futures_model_type"].str.contains("aggregate", case=False, na=False), "model_rank"] = 1
    df = df.sort_values(["commodity", "marketing_year", "model_forecast_date", "model_rank"])
    df = df.drop_duplicates(["commodity", "marketing_year", "model_forecast_date"], keep="first")

    df["ers_price_nominal_tonne"] = df.apply(convert_to_tonne, axis=1)
    df["forecast_year"] = df["model_forecast_date"].dt.year
    df["forecast_month"] = df["model_forecast_date"].dt.month
    df["forecast_day"] = df["model_forecast_date"].dt.day

    out = RETURNS_DIR / "ers_price_forecasts_clean.csv"
    df.to_csv(out, index=False)
    print(f"Wrote {out}")


if __name__ == "__main__":
    main()
