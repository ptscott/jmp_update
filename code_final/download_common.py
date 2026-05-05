import tarfile
import zipfile

import urllib3

urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

STATES = [
    "AK", "AL", "AZ", "AR", "CA", "CO", "CT", "DE", "FL", "GA", "HI",
    "ID", "IL", "IN", "IA", "KS", "KY", "LA", "ME", "MD", "MA", "MI",
    "MN", "MS", "MO", "MT", "NE", "NV", "NH", "NJ", "NM", "NY", "NC",
    "ND", "OH", "OK", "OR", "PA", "RI", "SC", "SD", "TN", "TX", "UT",
    "VT", "VA", "WA", "WV", "WI", "WY",
]


def unpack_archive(archive_path, out_dir):
    archive_path = archive_path.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    if archive_path.suffix == ".zip":
        with zipfile.ZipFile(archive_path) as zf:
            zf.extractall(out_dir)
    else:
        with tarfile.open(archive_path, "r:gz") as tf:
            tf.extractall(out_dir)


def cdl_urls(year):
    # Keep the workflow at 30m resolution. Recent NASS CDL releases are native
    # 10m, but NASS also posts 30m resampled files for continuity.
    return [
        f"https://www.nass.usda.gov/Research_and_Science/Cropland/Release/datasets/{year}_30m_cdls.zip",
        f"https://nassgeodata.gmu.edu/nass_data_cache/tar/{year}_cdls.tar.gz",
    ]
