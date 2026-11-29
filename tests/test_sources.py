"""Automated tests for the shipments pipeline (run with: pytest)."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from prepare_shipments import (  # noqa: E402
    VALID_STATUSES,
    derive_fields,
    flag_bad_rows,
    load_sources,
)


@pytest.fixture(scope="module")
def sources():
    return load_sources()


@pytest.fixture(scope="module")
def clean(sources):
    shipments, warehouses, carriers = sources
    return flag_bad_rows(derive_fields(shipments), warehouses, carriers)


def test_minimum_row_counts(sources):
    for df in sources:
        assert len(df) >= 500


def test_shipment_ids_are_unique(sources):
    shipments, _, _ = sources
    assert shipments["shipment_id"].is_unique


def test_warehouse_references_are_valid(sources):
    shipments, warehouses, _ = sources
    assert shipments["warehouse_id"].isin(warehouses["warehouse_id"]).all()


def test_carrier_references_are_valid(sources):
    shipments, _, carriers = sources
    assert shipments["carrier"].isin(carriers["carrier"]).all()


def test_status_values_are_valid(sources):
    shipments, _, _ = sources
    assert set(shipments["status"].unique()) <= VALID_STATUSES


def test_numeric_fields_are_positive(sources):
    shipments, _, _ = sources
    for col in ("distance_km", "weight_kg", "shipping_cost"):
        assert (shipments[col] > 0).all(), col


def test_delay_days_non_negative(clean):
    assert (clean["delay_days"].dropna() >= 0).all()


def test_is_late_matches_rule_for_delivered(clean):
    known = clean[~clean["is_in_transit"]]
    expected = known["actual_days"] > known["promised_days"]
    assert (known["is_late"].astype(bool) == expected).all()


def test_in_transit_rows_kept_with_unknown_outcome(clean, sources):
    shipments, _, _ = sources
    assert len(clean) == len(shipments)  # nothing deleted
    transit = clean[clean["is_in_transit"]]
    assert transit["is_late"].isna().all()
    assert transit["delay_days"].isna().all()


def test_cost_per_km_is_positive(clean):
    assert (clean["cost_per_km"] > 0).all()