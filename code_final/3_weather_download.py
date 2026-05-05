import io
import os
import shutil

import pandas as pd
import requests

try:
    import dropbox
except ImportError:
    dropbox = None

from download_common import unpack_archive
from paths import RAW_DIR, WEATHER_END_YEAR, WEATHER_START_YEAR

DROPBOX_BASE_URL = "https://www.dropbox.com/sh/fe844ythm9xhz25/AABMmYzeY44zP_CwuNa1BOgoa"


def main():
    weather_dir = RAW_DIR / "weather"
    weather_dir.mkdir(parents=True, exist_ok=True)

    access_token = os.environ.get("DROPBOX_ACCESS_TOKEN")
    dropbox_user = None
    if dropbox is not None and access_token:
        dropbox_user = dropbox.dropbox_client.Dropbox(access_token)

    weather_temp = RAW_DIR / "weather_temp"
    if weather_temp.exists():
        shutil.rmtree(weather_temp)
    weather_temp.mkdir(parents=True, exist_ok=True)

    try:
        if dropbox_user is None:
            print("Skipping Dropbox weather download: set DROPBOX_ACCESS_TOKEN to refresh the private weather archive.")
        else:
            for year in range(WEATHER_START_YEAR, WEATHER_END_YEAR + 1):
                out_dir = weather_dir / str(year)
                if out_dir.exists() and any(out_dir.iterdir()):
                    print(f"Weather {year}: already present, skipping")
                    continue
                out_dir.mkdir(parents=True, exist_ok=True)

                _, response = dropbox_user.sharing_get_shared_link_file(DROPBOX_BASE_URL, f"/year{year}.tgz")
                if response.status_code == 200:
                    archive_path = weather_temp / f"{year}.tgz"
                    with open(archive_path, "wb") as f:
                        for chunk in response.iter_content(chunk_size=4 * 1024 * 1024):
                            f.write(chunk)
                    unpack_archive(archive_path, out_dir)
                    archive_path.unlink()
    finally:
        shutil.rmtree(weather_temp, ignore_errors=True)

    grid_crosswalk_path = "https://www.dropbox.com/s/aul3wy67f1gu46v/linkGridnumberFIPS.dta?dl=1"
    grid_area_path = "https://www.dropbox.com/s/t9ay0zn37lbw870/cropArea.dta?dl=1"

    df_grid_crosswalk = pd.read_stata(io.BytesIO(requests.get(grid_crosswalk_path, timeout=120).content))
    df_grid_area = pd.read_stata(io.BytesIO(requests.get(grid_area_path, timeout=120).content))

    df_grid = df_grid_crosswalk.merge(df_grid_area, on="gridNumber")
    df_grid = df_grid[["gridNumber", "fips", "cropArea"]]
    df_grid.to_csv(weather_dir / "grid_info.csv", index=False)


if __name__ == "__main__":
    main()
