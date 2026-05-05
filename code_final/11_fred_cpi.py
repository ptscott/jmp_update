import shutil

import pandas as pd
import requests

from paths import RAW_DIR

FRED_CPI_URL = "https://fred.stlouisfed.org/graph/fredgraph.csv?id=CPIAUCSL"


def main():
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    cpi_path = RAW_DIR / "cpi.csv"
    legacy_path = RAW_DIR / "cpi_legacy_20230815.csv"
    fred_raw_path = RAW_DIR / "cpi_fred_raw.csv"

    if cpi_path.exists() and not legacy_path.exists():
        shutil.copy2(cpi_path, legacy_path)

    response = requests.get(FRED_CPI_URL, timeout=120)
    response.raise_for_status()
    fred_raw_path.write_bytes(response.content)

    df = pd.read_csv(fred_raw_path)
    df = df.rename(columns={"observation_date": "DATE"})
    if "DATE" not in df.columns or "CPIAUCSL" not in df.columns:
        raise RuntimeError("Unexpected FRED CPI file schema.")
    df["DATE"] = pd.to_datetime(df["DATE"]).dt.strftime("%-m/%-d/%Y")
    df.to_csv(cpi_path, index=False)
    print(f"Wrote {cpi_path} and preserved raw FRED download at {fred_raw_path}")


if __name__ == "__main__":
    main()
