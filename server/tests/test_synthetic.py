from __future__ import annotations

from safezones_server.synthetic import OUTPUT_COLUMNS, TAGS, frame_digest, make_synthetic_data

NOTEBOOK_COLUMNS = ["latitude", "longitude", "policeDistance", "buildingDistance", "marketDistance",
                    "busStationDistance", "roadType", "timestamp", "weather", "danger_tag", "confidence"]


def test_same_seed_gives_the_same_data():
    a = make_synthetic_data(n_rows=500, days=30, seed=1)
    b = make_synthetic_data(n_rows=500, days=30, seed=1)
    assert frame_digest(a) == frame_digest(b)
    assert frame_digest(a) != frame_digest(make_synthetic_data(n_rows=500, days=30, seed=2))


def test_columns_match_the_notebook_dataset():
    df = make_synthetic_data(n_rows=500, days=30, seed=1)
    assert list(df.columns[:11]) == NOTEBOOK_COLUMNS
    assert list(df.columns) == OUTPUT_COLUMNS
    assert len(df) == 500
    assert set(df["danger_tag"]) <= set(TAGS)
    assert df["latitude"].between(-2.1, -1.85).all() and df["longitude"].between(29.95, 30.3).all()


def test_flags_carry_no_votes():
    # Users can vote only on predictions, never on flags.
    df = make_synthetic_data(n_rows=300, days=30, seed=1)
    assert not {"upVotes", "downVotes"} & set(df.columns)


def test_sentinel_values_are_present():
    df = make_synthetic_data(n_rows=2000, days=30, seed=1)
    assert (df["policeDistance"] == 5.0).any() and (df["policeDistance"] == 0.0).any()
    assert (df["buildingDistance"] == 5.0).any()


def test_tags_depend_on_context():
    df = make_synthetic_data(n_rows=4000, days=60, seed=1)
    hours = df["timestamp"].str.slice(11, 13).astype(int)
    late = (hours >= 22) | (hours < 4)
    assert (df.loc[late, "danger_tag"] == "assault").mean() > 2 * (df.loc[~late, "danger_tag"] == "assault").mean()
    major = df["roadType"].isin(["primary", "trunk", "secondary"])
    assert (df.loc[major, "danger_tag"] == "accident").mean() > 2 * (df.loc[~major, "danger_tag"] == "accident").mean()
