"""Stage 2 (what): the danger-type classifier. ``kind="auto"`` picks the model on the newest 20% of flags."""

from __future__ import annotations

import logging
from typing import Dict, List, Optional, Tuple

import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import HistGradientBoostingClassifier, RandomForestClassifier
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, f1_score
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

from .config import DANGER_TAGS, MODEL_KINDS, ServerConfig
from .features import (
    CATEGORICAL_COLUMNS,
    NUMERICAL_COLUMNS,
    add_time_features,
    add_zone_history,
    blank_inputs,
    prepare_data,
)
from .grid_layers import load_grid_layers
from .road_features import load_road_places

log = logging.getLogger(__name__)

# A more complex model must beat the best simpler one by this much validation accuracy.
SELECTION_MARGIN = 0.01


def create_preprocessing_pipeline(categorical_cols: List[str], numerical_cols: List[str]) -> ColumnTransformer:
    numerical_transformer = Pipeline(steps=[
        ("imputer", SimpleImputer(strategy="median", keep_empty_features=True)),
        ("scaler", StandardScaler()),
    ])
    categorical_transformer = Pipeline(steps=[
        ("imputer", SimpleImputer(strategy="most_frequent")),
        ("onehot", OneHotEncoder(handle_unknown="ignore", sparse_output=False)),
    ])
    return ColumnTransformer(transformers=[
        ("num", numerical_transformer, numerical_cols),
        ("cat", categorical_transformer, categorical_cols),
    ])


def build_model(kind: str, seed: int = 42):
    if kind == "logistic_regression":
        return LogisticRegression(max_iter=2000, C=1.0)
    if kind == "random_forest":
        return RandomForestClassifier(n_estimators=200, min_samples_leaf=3, n_jobs=1, random_state=seed)
    if kind == "gradient_boosting":
        return HistGradientBoostingClassifier(max_iter=100, learning_rate=0.1, max_leaf_nodes=15,
                                              random_state=seed)
    raise ValueError(f"Unknown model kind {kind!r}; choose from {MODEL_KINDS}")


def training_frame(flags: pd.DataFrame, config: ServerConfig) -> Tuple[pd.DataFrame, pd.Series]:
    """Features and labels for every flag, with zone history as known before the flag's day."""
    flags = add_time_features(flags, config.timezone)
    flags = add_zone_history(flags, config.grid_size, config.lookback_days, config.half_life_days, config.timezone)
    X, y = prepare_data(flags, config.timezone, load_road_places(config.road_features_path),
                        load_grid_layers(config.grid_layers_path))
    return blank_inputs(X, config.disabled_inputs), y


class DangerClassifier:
    def __init__(self, kind: str = "auto", seed: int = 42):
        self.kind = kind
        self.seed = seed
        self.preprocessor: Optional[ColumnTransformer] = None
        self.model = None
        self.validation: Dict[str, Dict[str, float]] = {}

    def _fit_one(self, kind: str, X: pd.DataFrame, y: pd.Series):
        preprocessor = create_preprocessing_pipeline(CATEGORICAL_COLUMNS, NUMERICAL_COLUMNS)
        model = build_model(kind, self.seed)
        model.fit(preprocessor.fit_transform(X), y.to_numpy())
        return preprocessor, model

    def select_model(self, X: pd.DataFrame, y: pd.Series, validation_share: float = 0.2) -> str:
        """Best kind by accuracy on the newest ``validation_share`` of rows."""
        cut = int(len(X) * (1 - validation_share))
        X_fit, y_fit, X_val, y_val = X.iloc[:cut], y.iloc[:cut], X.iloc[cut:], y.iloc[cut:]
        best_kind, best_score = None, 0.0
        for kind in MODEL_KINDS:
            preprocessor, model = self._fit_one(kind, X_fit, y_fit)
            pred = model.predict(preprocessor.transform(X_val))
            acc = float(accuracy_score(y_val, pred))
            self.validation[kind] = {"accuracy": acc, "macro_f1": float(f1_score(y_val, pred, average="macro"))}
            log.info("Validation %s: accuracy %.3f", kind, acc)
            # The simplest kind is the starting point; a later one replaces the best so far only if it
            # beats it by the margin.
            if best_kind is None or acc > best_score + SELECTION_MARGIN:
                best_kind, best_score = kind, acc
        return best_kind

    def fit(self, X: pd.DataFrame, y: pd.Series) -> DangerClassifier:
        """Fit on rows sorted oldest first (needed for the time-ordered model selection)."""
        if self.kind == "auto":
            self.kind = self.select_model(X, y)
        self.preprocessor, self.model = self._fit_one(self.kind, X, y)
        return self

    def predict_proba(self, X: pd.DataFrame) -> pd.DataFrame:
        """Columns in ``DANGER_TAGS`` order."""
        proba = self.model.predict_proba(self.preprocessor.transform(X))
        frame = pd.DataFrame(proba, columns=list(self.model.classes_), index=X.index)
        return frame.reindex(columns=list(DANGER_TAGS), fill_value=0.0)

    def predict(self, X: pd.DataFrame) -> np.ndarray:
        proba = self.predict_proba(X)
        return proba.columns.to_numpy()[proba.to_numpy().argmax(axis=1)]


def train_danger_model(flags: pd.DataFrame, config: ServerConfig,
                       kind: Optional[str] = None) -> Optional[DangerClassifier]:
    """None when there are too few flags or only one tag (use the baseline then)."""
    flags = flags.sort_values("createdAt").reset_index(drop=True)
    if len(flags) < config.min_training_flags or flags["dangerTag"].nunique() < 2:
        log.warning("Not training the classifier: %d flags, %d tags (need %d flags and 2 tags)",
                    len(flags), flags["dangerTag"].nunique(), config.min_training_flags)
        return None
    X, y = training_frame(flags, config)
    kind = kind or config.classifier_model
    return DangerClassifier(kind=kind, seed=config.seed).fit(X, y)
