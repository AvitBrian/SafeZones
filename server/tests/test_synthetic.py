from __future__ import annotations

from safezones_server.synthetic import frame_digest, make_synthetic_data


def test_same_seed_gives_the_same_data():
    a = make_synthetic_data(n_rows=500, days=30, seed=1)
    b = make_synthetic_data(n_rows=500, days=30, seed=1)
    assert frame_digest(a) == frame_digest(b)
    assert frame_digest(a) != frame_digest(make_synthetic_data(n_rows=500, days=30, seed=2))
