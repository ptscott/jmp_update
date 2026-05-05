import shutil

import pandas as pd

from paths import RAW_DIR

INDEXMUNDI_URL = "https://www.indexmundi.com/commodities/"

COMMODITIES = {
    "corn": "corn",
    "beans": "soybeans",
    "wheat": "wheat",
    "riz": "rice",
    "cotton": "cotton",
    "sorghum": "sorghum",
}


def preserve_existing(path, snapshot_dir):
    if path.exists():
        snapshot_dir.mkdir(parents=True, exist_ok=True)
        snapshot_path = snapshot_dir / path.name
        if not snapshot_path.exists():
            shutil.copy2(path, snapshot_path)


def read_indexmundi_table(commodity):
    url = f"{INDEXMUNDI_URL}?commodity={commodity}&months=360"
    tables = pd.read_html(url, attrs={"id": "gvPrices"})
    if not tables:
        raise RuntimeError(f"No IndexMundi price table found for {commodity}.")
    df = tables[0].copy()
    df = df[df["Month"].notna() & df["Price"].notna()]
    df["date"] = pd.to_datetime(df["Month"], format="%b %Y", errors="coerce")
    df = df[df["date"].notna()].copy()
    df["month"] = df["date"].dt.strftime("%b-%y")
    df["price"] = pd.to_numeric(df["Price"], errors="coerce")
    df = df[df["price"].notna()]
    return df[["month", "price"]]


def main():
    spot_dir = RAW_DIR / "spot"
    snapshot_dir = spot_dir / "legacy_snapshot"
    spot_dir.mkdir(parents=True, exist_ok=True)

    manifest_rows = []
    for filename_stem, commodity in COMMODITIES.items():
        out_path = spot_dir / f"{filename_stem}.csv"
        preserve_existing(out_path, snapshot_dir)
        df = read_indexmundi_table(commodity)
        df.to_csv(out_path, index=False)
        manifest_rows.append(
            {
                "file": out_path.name,
                "commodity": commodity,
                "first_month": df["month"].iloc[0],
                "last_month": df["month"].iloc[-1],
                "rows": len(df),
            }
        )
        print(f"Wrote {out_path}: {df['month'].iloc[0]} to {df['month'].iloc[-1]}")

    pd.DataFrame(manifest_rows).to_csv(spot_dir / "manifest.csv", index=False)


if __name__ == "__main__":
    main()
