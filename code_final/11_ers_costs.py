import csv
import re
import shutil
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urljoin

import pandas as pd
import requests
from openpyxl import load_workbook

from paths import RAW_DIR

ERS_COSTS_PAGE = "https://ers.usda.gov/data-products/commodity-costs-and-returns"

COMMODITIES = {
    "Barley": "BarleyCostReturn.xlsx",
    "Corn": "CornCostReturn.xlsx",
    "Cotton": "CottonCostReturn.xlsx",
    "Oats": "OatsCostReturn.xlsx",
    "Rice": "RiceCostReturn.xlsx",
    "Sorghum": "SorghumCostReturn.xlsx",
    "Soybeans": "SoybeansCostReturn.xlsx",
    "Wheat": "WheatCostReturn.xlsx",
}

REQUIRED_COLUMNS = {
    "Commodity",
    "Category",
    "Item",
    "Item2",
    "Units",
    "Region",
    "Country",
    "Year",
    "Value",
}


def find_recent_xlsx_links(page_html):
    recent = page_html.split("Recent Cost and Returns", 1)[-1]
    recent = recent.split("Cost-of-Production Forecasts", 1)[0]
    links = {}
    for commodity in COMMODITIES:
        pattern = (
            rf"<h3[^>]*>\s*{re.escape(commodity)}\s*</h3>"
            rf".*?href=\"([^\"]+\.xlsx[^\"]*)\""
        )
        match = re.search(pattern, recent, flags=re.IGNORECASE | re.DOTALL)
        if not match:
            raise RuntimeError(f"Could not find XLSX link for {commodity}.")
        links[commodity] = urljoin(ERS_COSTS_PAGE, match.group(1).replace("&amp;", "&"))
    return links


def find_forecast_xlsx_link(page_html):
    forecast_section = page_html.split("Cost-of-Production Forecasts", 1)[-1]
    match = re.search(r'href=\"([^\"]+cost-of-production-forecasts[^\"]+\.xlsx[^\"]*)\"', forecast_section)
    if not match:
        return None
    return urljoin(ERS_COSTS_PAGE, match.group(1).replace("&amp;", "&"))


def download_file(url, out_path):
    response = requests.get(url, timeout=120)
    response.raise_for_status()
    out_path.write_bytes(response.content)


def normalize_machine_readable_sheet(path):
    workbook = load_workbook(path)
    target = "Data sheet (machine readable)"
    if target in workbook.sheetnames:
        return
    for sheet_name in workbook.sheetnames:
        if "machine readable" in sheet_name.lower():
            workbook[sheet_name].title = "__machine_readable_tmp__"
            workbook["__machine_readable_tmp__"].title = target
            workbook.save(path)
            return
    raise RuntimeError(f"{path.name} has no machine-readable data sheet.")


def read_machine_readable_sheet(path):
    excel = pd.ExcelFile(path)
    for sheet_name in excel.sheet_names:
        if "machine readable" in sheet_name.lower():
            return pd.read_excel(path, sheet_name=sheet_name)
    raise RuntimeError(f"{path.name} has no machine-readable data sheet.")


def validate_recent_workbook(path):
    normalize_machine_readable_sheet(path)
    df = read_machine_readable_sheet(path)
    missing = REQUIRED_COLUMNS - set(df.columns)
    if missing:
        missing_cols = ", ".join(sorted(missing))
        raise RuntimeError(f"{path.name} is missing expected columns: {missing_cols}")

    total_operating = df[df["Item"].eq("Total, operating costs")].copy()
    if total_operating.empty:
        raise RuntimeError(f"{path.name} has no 'Total, operating costs' rows.")
    total_operating["Year"] = pd.to_numeric(total_operating["Year"], errors="coerce")
    return {
        "rows": len(df),
        "cost_rows": len(total_operating),
        "min_year": int(total_operating["Year"].min()),
        "max_year": int(total_operating["Year"].max()),
        "regions": int(total_operating["Region"].nunique()),
    }


def copy_manual_snapshot(source_dir, snapshot_dir):
    snapshot_dir.mkdir(parents=True, exist_ok=True)
    for filename in COMMODITIES.values():
        source = source_dir / filename
        dest = snapshot_dir / filename
        if source.exists() and not dest.exists():
            shutil.copy2(source, dest)


def load_total_operating(folder, filename):
    path = folder / filename
    if not path.exists():
        return pd.DataFrame()
    df = read_machine_readable_sheet(path)
    df = df[df["Item"].eq("Total, operating costs")].copy()
    df["Year"] = pd.to_numeric(df["Year"], errors="coerce")
    df["Value"] = pd.to_numeric(df["Value"], errors="coerce")
    return df[["Commodity", "Region", "Year", "Value"]]


def write_manual_public_comparison(manual_dir, public_dir):
    rows = []
    for commodity, filename in COMMODITIES.items():
        old = load_total_operating(manual_dir, filename)
        new = load_total_operating(public_dir, filename)
        if old.empty or new.empty:
            rows.append(
                {
                    "commodity": commodity,
                    "old_max_year": "",
                    "public_max_year": "",
                    "common_rows": 0,
                    "max_abs_diff_common": "",
                }
            )
            continue

        merged = old.merge(new, on=["Commodity", "Region", "Year"], suffixes=("_old", "_public"))
        rows.append(
            {
                "commodity": commodity,
                "old_max_year": int(old["Year"].max()),
                "public_max_year": int(new["Year"].max()),
                "common_rows": len(merged),
                "max_abs_diff_common": (merged["Value_old"] - merged["Value_public"]).abs().max(),
            }
        )

    out_path = public_dir / "manual_public_comparison.csv"
    with out_path.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)


def main():
    manual_dir = RAW_DIR / "costs_ers"
    snapshot_dir = RAW_DIR / "costs_ers_manual_snapshot"
    public_dir = RAW_DIR / "costs_ers_public"
    public_dir.mkdir(parents=True, exist_ok=True)

    copy_manual_snapshot(manual_dir, snapshot_dir)

    response = requests.get(ERS_COSTS_PAGE, timeout=120)
    response.raise_for_status()
    page_html = response.text

    links = find_recent_xlsx_links(page_html)
    forecast_link = find_forecast_xlsx_link(page_html)
    downloaded_at = datetime.now(timezone.utc).isoformat()

    manifest_rows = []
    for commodity, url in links.items():
        out_path = public_dir / COMMODITIES[commodity]
        print(f"Downloading {commodity}: {url}")
        download_file(url, out_path)
        info = validate_recent_workbook(out_path)
        manifest_rows.append(
            {
                "commodity": commodity,
                "source_url": url,
                "local_file": str(out_path),
                "downloaded_at_utc": downloaded_at,
                **info,
            }
        )

    if forecast_link:
        forecast_path = public_dir / "CostProductionForecasts.xlsx"
        print(f"Downloading cost-of-production forecasts: {forecast_link}")
        download_file(forecast_link, forecast_path)

    manifest_path = public_dir / "manifest.csv"
    with manifest_path.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=manifest_rows[0].keys())
        writer.writeheader()
        writer.writerows(manifest_rows)

    write_manual_public_comparison(manual_dir, public_dir)
    print(f"Wrote {manifest_path}")
    print(f"Manual snapshot is preserved at {snapshot_dir}")


if __name__ == "__main__":
    main()
