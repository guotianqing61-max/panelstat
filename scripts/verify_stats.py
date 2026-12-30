#!/usr/bin/env python3
"""Cross-check panelstat's statistics against NumPy on examples/firms.csv.

panelstat (MoonBit) and this script implement the same definitions
independently: sample SD (ddof=1), type-7 linear-interpolation quantiles
(NumPy's default ``method="linear"``), pairwise-deletion Pearson
correlation, and 1%/99% winsorizing by clipping.  The expected values
below are panelstat's own output for ``examples/firms.csv``
(``moon run cmd/main -- examples/firms.csv``); this script recomputes
them with NumPy and fails if any value disagrees beyond tolerance.

Usage:  python3 scripts/verify_stats.py
Requires: numpy (only for this check; panelstat itself has no deps).
"""

import csv
import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
CSV_PATH = ROOT / "examples" / "firms.csv"
MISSING = {"", "NA", "N/A", ".", "null", "NULL"}

# panelstat output on examples/firms.csv (descriptive table is printed
# to 4 decimals, hence the looser tolerance for those entries).
EXPECTED_TABLE = {
    # var: (n, mean, sd, min, p25, median, p75, max)
    "roa": (8, 0.1031, 0.1269, 0.0310, 0.0448, 0.0565, 0.0905, 0.4120),
    "lev": (9, 0.4100, 0.1208, 0.2600, 0.2800, 0.4100, 0.5200, 0.5700),
    "size": (9, 21.5111, 1.0659, 20.1000, 20.6000, 21.5000, 22.4000, 23.0000),
}
EXPECTED_CORR_ROA_LEV = -0.6158763473806923
EXPECTED_ROA_WINSOR_MAX = 0.3898099999999999  # 99th pct, type-7


def load_column(rows, name):
    """Return a float array with NaN for missing markers, like panelstat."""
    out = []
    for row in rows:
        cell = (row.get(name) or "").strip()
        out.append(np.nan if cell in MISSING else float(cell))
    return np.array(out, dtype=float)


def check(label, got, expected, tol):
    ok = math.isclose(got, expected, rel_tol=0.0, abs_tol=tol)
    print(f"{'OK ' if ok else 'FAIL'} {label}: numpy={got!r} panelstat={expected!r}")
    return ok


def main():
    with CSV_PATH.open(newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))

    all_ok = True
    columns = {}
    for var, expected in EXPECTED_TABLE.items():
        col = load_column(rows, var)
        columns[var] = col
        present = col[~np.isnan(col)]
        got = (
            len(present),
            float(np.mean(present)),
            float(np.std(present, ddof=1)),  # sample SD, as in Stata
            float(np.min(present)),
            float(np.quantile(present, 0.25, method="linear")),  # type-7
            float(np.quantile(present, 0.50, method="linear")),
            float(np.quantile(present, 0.75, method="linear")),
            float(np.max(present)),
        )
        labels = ("n", "mean", "sd", "min", "p25", "median", "p75", "max")
        for label, g, e in zip(labels, got, expected):
            # Table values are printed to 4 decimals by panelstat, so
            # allow half a unit in the last printed place (plus float
            # slack for exact .xxxx5 rounding boundaries).
            all_ok &= check(f"{var}.{label}", g, e, tol=6e-5)

    # Pairwise-deletion Pearson correlation, as in Stata `pwcorr`.
    roa, lev = columns["roa"], columns["lev"]
    pairs = ~(np.isnan(roa) | np.isnan(lev))
    corr = float(np.corrcoef(roa[pairs], lev[pairs])[0, 1])
    all_ok &= check("corr(roa, lev)", corr, EXPECTED_CORR_ROA_LEV, tol=1e-12)

    # 1%/99% winsorize: clip to the type-7 quantiles, input untouched.
    present = roa[~np.isnan(roa)]
    lo, hi = np.quantile(present, [0.01, 0.99], method="linear")
    winsor_max = float(np.max(np.clip(present, lo, hi)))
    all_ok &= check("roa winsorized max", winsor_max,
                    EXPECTED_ROA_WINSOR_MAX, tol=1e-12)

    print("All cross-checks passed." if all_ok else "MISMATCH found.")
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
