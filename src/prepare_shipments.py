"""Phase 2 - Python data quality: validate, derive fields, save clean data + report.

Run from the project root:  python src/prepare_shipments.py
Original CSVs in data/ are never modified.
"""
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "data"
OUT_DIR = DATA_DIR / "processed"

VALID_STATUSES = {"Delivered", "Delayed", "In Transit", "Returned"}


def load_sources(data_dir: Path = DATA_DIR):
    """Load the three source CSVs (dates parsed day-first, e.g. 14-05-2025)."""
    shipments = pd.read_csv(data_dir / "shipments.csv")
    warehouses = pd.read_csv(data_dir / "warehouses.csv")
    carriers = pd.read_csv(data_dir / "carriers.csv")
    for col in ("order_date", "delivery_date"):
        shipments[col] = pd.to_datetime(shipments[col], format="ISO8601", errors="coerce")
    return shipments, warehouses, carriers


def _find_col(df: pd.DataFrame, candidates):
    """Return the first matching column name (handles warehouse vs warehouse_id etc.)."""
    for c in candidates:
        if c in df.columns:
            return c
    raise KeyError(f"None of {candidates} found in {list(df.columns)}")


def validate(shipments, warehouses, carriers) -> dict:
    """Run quality checks and return a dict of results (counts of problems)."""
    wh_col = _find_col(shipments, ["warehouse_id", "warehouse"])
    car_col = _find_col(shipments, ["carrier", "carrier_id"])
    wh_key = _find_col(warehouses, ["warehouse_id"])
    car_key = _find_col(carriers, ["carrier", "carrier_id"])

    results = {
        "rows_shipments": len(shipments),
        "rows_warehouses": len(warehouses),
        "rows_carriers": len(carriers),
        "duplicate_shipment_ids": int(shipments["shipment_id"].duplicated().sum()),
        "null_counts": shipments.isna().sum().to_dict(),
        "unparsed_order_dates": int(shipments["order_date"].isna().sum()),
        "non_positive_distance": int((shipments["distance_km"] <= 0).sum()),
        "non_positive_weight": int((shipments["weight_kg"] <= 0).sum()),
        "non_positive_cost": int((shipments["shipping_cost"] <= 0).sum()),
        "invalid_warehouse_refs": int((~shipments[wh_col].isin(warehouses[wh_key])).sum()),
        "invalid_carrier_refs": int((~shipments[car_col].isin(carriers[car_key])).sum()),
        "invalid_status": int((~shipments["status"].isin(VALID_STATUSES)).sum()),
        "delivered_before_order": int((shipments["delivery_date"] < shipments["order_date"]).sum()),
    }
    return results


def derive_fields(shipments: pd.DataFrame) -> pd.DataFrame:
    """Add is_late, delay_days, cost_per_km, is_in_transit and a data-quality flag.

    In-transit shipments (no delivery date) are KEPT: their is_late/delay_days
    stay null because the outcome is not known yet.
    """
    df = shipments.copy()

    # Fill actual_days from dates only if it is missing but a delivery date exists
    from_dates = (df["delivery_date"] - df["order_date"]).dt.days
    df["actual_days"] = df["actual_days"].fillna(from_dates)

        # In transit = status says so OR no delivery date yet
    df["is_in_transit"] = (df["status"] == "In Transit") | df["delivery_date"].isna()

    # actual_days is only a real outcome once the shipment has been delivered
    known = ~df["is_in_transit"] & df["actual_days"].notna()

    df["is_late"] = pd.array([pd.NA] * len(df), dtype="boolean")
    df.loc[known, "is_late"] = df.loc[known, "actual_days"] > df.loc[known, "promised_days"]

    df["delay_days"] = np.where(
        known, (df["actual_days"] - df["promised_days"]).clip(lower=0), np.nan
    )

    df["cost_per_km"] = (df["shipping_cost"] / df["distance_km"]).where(df["distance_km"] > 0)
    return df


def flag_bad_rows(df, warehouses, carriers) -> pd.DataFrame:
    """Mark invalid rows with a reason instead of deleting them."""
    wh_col = _find_col(df, ["warehouse_id", "warehouse"])
    car_col = _find_col(df, ["carrier", "carrier_id"])
    car_key = _find_col(carriers, ["carrier", "carrier_id"])

    reasons = pd.Series("", index=df.index)

    def add(mask, text):
        nonlocal reasons
        reasons = reasons.where(~mask, reasons + text + ";")

    add(df["shipment_id"].duplicated(keep="first"), "duplicate_id")
    add(df["distance_km"] <= 0, "bad_distance")
    add(df["weight_kg"] <= 0, "bad_weight")
    add(df["shipping_cost"] <= 0, "bad_cost")
    add(~df[wh_col].isin(warehouses["warehouse_id"]), "bad_warehouse")
    add(~df[car_col].isin(carriers[car_key]), "bad_carrier")
    df = df.copy()
    df["dq_issues"] = reasons
    df["is_valid"] = reasons.eq("")
    return df


def write_report(results: dict, clean: pd.DataFrame, path: Path) -> None:
    lines = ["# Data Quality Report - shipments", ""]
    lines += [f"- Rows loaded: {results['rows_shipments']}",
              f"- Rows in clean dataset: {len(clean)} (no records deleted)",
              f"- Rows flagged invalid: {int((~clean['is_valid']).sum())}",
              f"- In-transit shipments kept (no delivery date): {int(clean['is_in_transit'].sum())}",
              ""]
    lines.append("## Checks")
    for k, v in results.items():
        if k not in ("null_counts",) and not k.startswith("rows_"):
            lines.append(f"- {k}: {v}")
    lines += ["", "## Null counts per column"]
    lines += [f"- {c}: {n}" for c, n in results["null_counts"].items()]
    lines += ["", "## Derived fields",
              "- is_late = actual_days > promised_days (null when still in transit)",
              "- delay_days = max(actual_days - promised_days, 0)",
              "- cost_per_km = shipping_cost / distance_km",
              "", "## Late-delivery summary",
              f"- Late: {int((clean['is_late'] == True).sum())}",  # noqa: E712
              f"- On time: {int((clean['is_late'] == False).sum())}",  # noqa: E712
              f"- Unknown (in transit): {int(clean['is_late'].isna().sum())}"]
    path.write_text("\n".join(lines), encoding="utf-8")


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    shipments, warehouses, carriers = load_sources()
    results = validate(shipments, warehouses, carriers)
    clean = derive_fields(shipments)
    clean = flag_bad_rows(clean, warehouses, carriers)
    clean.to_csv(OUT_DIR / "shipments_clean.csv", index=False)
    write_report(results, clean, OUT_DIR / "quality_report.md")
    print(f"Saved {len(clean)} rows to {OUT_DIR / 'shipments_clean.csv'}")
    print(f"Report: {OUT_DIR / 'quality_report.md'}")


if __name__ == "__main__":
    main()