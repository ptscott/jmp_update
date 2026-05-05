import shutil

import requests

from download_common import cdl_urls, unpack_archive
from paths import CDL_END_YEAR, CDL_START_YEAR, RAW_DIR


def main():
    cropscape_dir = RAW_DIR / "cropscape"
    cropscape_dir.mkdir(parents=True, exist_ok=True)

    temp_dir = RAW_DIR / "cropscape_temp"
    if temp_dir.exists():
        shutil.rmtree(temp_dir)
    temp_dir.mkdir(parents=True, exist_ok=True)

    try:
        for year in range(CDL_START_YEAR, CDL_END_YEAR + 1):
            out_dir = cropscape_dir / str(year)
            if out_dir.exists() and any(out_dir.iterdir()):
                print(f"CDL {year}: already present, skipping")
                continue

            out_dir.mkdir(parents=True, exist_ok=True)
            downloaded = False
            for url in cdl_urls(year):
                print(f"CDL {year}: trying {url}")
                response = requests.get(url, verify=False, stream=True, timeout=300)
                if response.status_code != 200:
                    continue

                suffix = ".zip" if url.endswith(".zip") else ".tar.gz"
                archive_path = temp_dir / f"{year}{suffix}"
                with open(archive_path, "wb") as f:
                    for chunk in response.iter_content(chunk_size=4 * 1024 * 1024):
                        if chunk:
                            f.write(chunk)

                unpack_archive(archive_path, out_dir)
                archive_path.unlink()
                downloaded = True
                break

            if not downloaded:
                print(f"CDL {year}: no public 30m download found")
    finally:
        shutil.rmtree(temp_dir, ignore_errors=True)


if __name__ == "__main__":
    main()
