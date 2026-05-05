import re

import numpy as np
import pandas as pd
from scipy import sparse

from paths import DATA_DIR, PROCESSED_DIR, READY_DIR


def main():
    predictions = pd.read_stata(
        READY_DIR / "expected_yields_temp.dta",
        columns=[
            "fips",
            "year",
            "cropindex",
            "yhat_y1",
            "yhat_y2",
            "yhat_y3",
            "yhat_y4",
            "yhat_y5",
        ],
    )
    weights = pd.read_stata(PROCESSED_DIR / "county_data" / "county_weights_all.dta")

    weight_cols = sorted(
        [c for c in weights.columns if re.fullmatch(r"w\d+", c)],
        key=lambda c: int(c[1:]),
    )
    target_zids = np.array([int(c[1:]) for c in weight_cols], dtype=np.int32)
    source_fips = weights["fips"].astype(np.int64).to_numpy()
    source_index = pd.Series(np.arange(len(source_fips), dtype=np.int32), index=source_fips)

    weight_matrix = sparse.csr_matrix(weights[weight_cols].to_numpy(dtype=np.float32))
    weight_matrix_t = weight_matrix.transpose().tocsr()

    predictions["source_index"] = predictions["fips"].astype(np.int64).map(source_index)
    predictions = predictions[predictions["source_index"].notna()].copy()
    predictions["source_index"] = predictions["source_index"].astype(np.int32)

    out_frames = []
    for (year, cropindex), group in predictions.groupby(["year", "cropindex"], sort=True):
        frame = pd.DataFrame(
            {
                "zid": target_zids,
                "year": int(year),
                "cropindex": int(cropindex),
            }
        )
        for spec in range(1, 6):
            values = np.full(len(source_fips), np.nan, dtype=np.float64)
            idx = group["source_index"].to_numpy()
            values[idx] = group[f"yhat_y{spec}"].to_numpy(dtype=np.float64)

            ok = np.isfinite(values)
            numerator = weight_matrix_t.dot(np.nan_to_num(values, nan=0.0))
            denominator = weight_matrix_t.dot(ok.astype(np.float64))
            imputed = np.divide(
                numerator,
                denominator,
                out=np.full_like(numerator, np.nan, dtype=np.float64),
                where=denominator != 0,
            )
            frame[f"yimpute_y{spec}"] = imputed
        out_frames.append(frame)

    out = pd.concat(out_frames, ignore_index=True)
    out = out.sort_values(["zid", "cropindex", "year"])
    out.to_stata(PROCESSED_DIR / "yimpute.data", write_index=False, version=118)


if __name__ == "__main__":
    main()
