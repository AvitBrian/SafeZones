from __future__ import annotations

import pandas as pd
import pytest

from safezones_server.classifier import DangerClassifier, train_danger_model, training_frame
from safezones_server.config import DANGER_TAGS, ServerConfig
from safezones_server.pipeline import predict_dangers_pipeline, window_contexts


def test_classifier_learns_and_predicts_app_tags(synthetic_flags, config):
    X, y = training_frame(synthetic_flags, config)
    cut = int(len(X) * 0.8)
    model = DangerClassifier(kind="logistic_regression").fit(X.iloc[:cut], y.iloc[:cut])
    proba = model.predict_proba(X.iloc[cut:])
    assert list(proba.columns) == list(DANGER_TAGS)
    assert proba.sum(axis=1).to_numpy() == pytest.approx(1.0)
    predicted = model.predict(X.iloc[cut:])
    assert set(predicted) <= set(DANGER_TAGS)
    majority = (y.iloc[cut:] == y.iloc[:cut].value_counts().idxmax()).mean()
    assert (predicted == y.iloc[cut:].to_numpy()).mean() > majority  # beats "most common tag" on this data


def test_model_selection_records_validation_scores(synthetic_flags, config):
    X, y = training_frame(synthetic_flags.head(600), config)
    model = DangerClassifier(kind="auto").fit(X, y)
    assert model.kind in model.validation
    assert set(model.validation) == {"logistic_regression", "random_forest", "gradient_boosting"}


def test_too_few_flags_means_no_classifier(synthetic_flags):
    assert train_danger_model(synthetic_flags.head(20), ServerConfig()) is None


def test_window_contexts_are_the_next_hours_of_the_window():
    now = pd.Timestamp("2025-03-01 18:30", tz="Africa/Kigali").tz_convert("UTC")
    hours = window_contexts("night", now, "Africa/Kigali").tz_convert("Africa/Kigali")
    assert sorted(h.hour for h in hours) == [0, 1, 2, 3, 4, 21, 22, 23]
    assert all(h >= now.floor("h") for h in hours)


def test_pipeline_combines_both_stages(synthetic_flags, config):
    now = synthetic_flags["createdAt"].max() + pd.Timedelta(seconds=1)
    prediction = predict_dangers_pipeline(synthetic_flags, now, config)
    zones = prediction.zones
    assert prediction.method == "hotspot+classifier"
    assert not zones.empty
    assert set(zones["timeOfDay"]) <= {"morning", "afternoon", "evening", "night"}
    assert (zones["confidence"] - zones["zoneProbability"] * zones["tagProbability"]).abs().max() < 1e-9
    assert zones["dangerTag"].isin(DANGER_TAGS).all()
