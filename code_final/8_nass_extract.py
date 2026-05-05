# This file downloads the latest NASS QuickStats crops bulk file and extracts
# the lines used by the Stata cleaning scripts.

import gzip
import re
import shutil
from urllib.parse import urljoin

import requests

from paths import PROCESSED_DIR, RAW_DIR

NASS_DATASETS_PAGE = "https://www.nass.usda.gov/datasets"


def find_latest_crops_bulk_url():
    response = requests.get(NASS_DATASETS_PAGE, timeout=120)
    response.raise_for_status()
    matches = re.findall(r'href="([^"]*(qs\.crops_\d+\.txt\.gz))"', response.text)
    if not matches:
        raise RuntimeError("Could not find a qs.crops_*.txt.gz link on the NASS datasets page.")
    href, filename = sorted(matches, key=lambda m: m[1])[-1]
    return urljoin(NASS_DATASETS_PAGE + "/", href), filename


def download_latest_crops_bulk(crop_totals):
    crop_totals.mkdir(parents=True, exist_ok=True)
    url, filename = find_latest_crops_bulk_url()
    out_path = crop_totals / filename
    if out_path.exists() and out_path.stat().st_size > 0:
        print(f"NASS crops bulk file already present: {out_path}")
        return out_path

    legacy_dir = crop_totals / "legacy_snapshot"
    legacy_dir.mkdir(parents=True, exist_ok=True)
    for old_path in crop_totals.glob("qs.crops_*.txt*"):
        snapshot_path = legacy_dir / old_path.name
        if old_path.is_file() and not snapshot_path.exists():
            print(f"Preserving previous NASS crops bulk file: {snapshot_path}")
            shutil.copy2(old_path, snapshot_path)

    temp_path = out_path.with_suffix(out_path.suffix + ".part")
    print(f"Downloading {url}")
    with requests.get(url, stream=True, timeout=300) as response:
        response.raise_for_status()
        with open(temp_path, "wb") as f:
            for chunk in response.iter_content(chunk_size=8 * 1024 * 1024):
                if chunk:
                    f.write(chunk)
    temp_path.rename(out_path)
    return out_path


def open_text(path):
    if str(path).endswith(".gz"):
        return gzip.open(path, "rt", errors="replace")
    return open(path, "r", errors="replace")


def extract_relevant_lines(path):
    if not path.is_file():
        raise FileNotFoundError(f"File does not exist: {path}")

    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    outputs = {
        "area_planted": open(PROCESSED_DIR / "area_planted.txt", "w"),
        "preceived": open(PROCESSED_DIR / "preceived.txt", "w"),
        "yields": open(PROCESSED_DIR / "yields.txt", "w"),
        "area": open(PROCESSED_DIR / "area.txt", "w"),
        "rents": open(PROCESSED_DIR / "rents.txt", "w"),
    }
    try:
        with open_text(path) as file:
            for line in file:
                line = line.replace("\x00", "")
                if "AREA PLANTED" in line:
                    outputs["area_planted"].write(line)
                if "PRICE" in line:
                    outputs["preceived"].write(line)
                if "YIELD" in line:
                    outputs["yields"].write(line)
                if "AREA" in line:
                    outputs["area"].write(line)
                if "PASTURE" in line:
                    outputs["rents"].write(line)
    finally:
        for output in outputs.values():
            output.close()


def main():
    crop_totals = RAW_DIR / "crop_totals"
    download_latest_crops_bulk(crop_totals)
    matches = sorted(crop_totals.glob("qs.crops_*.txt")) + sorted(crop_totals.glob("qs.crops_*.txt.gz"))
    file_path = matches[-1] if matches else crop_totals / "qs.crops_20230616.txt"
    extract_relevant_lines(file_path)


if __name__ == "__main__":
    main()
