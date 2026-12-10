"""Plain SVG charts for the evaluation figures (no plotting library)."""

from __future__ import annotations

from html import escape
from typing import Dict, List, Optional, Sequence, Tuple

SERIES = ("#257de0", "#f47230", "#00b894")
BASELINE = "#8c959f"
TEXT = "#1f2328"
MUTED = "#59636e"
GRID = "#d1d9e0"
SURFACE = "#ffffff"
FONT = "-apple-system, BlinkMacSystemFont, Segoe UI, Noto Sans, Helvetica, Arial, sans-serif"


def _svg(width: int, height: int, body: str, title: str) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" '
        f'role="img" aria-label="{escape(title)}" style="font-family:{FONT};font-size:12px">'
        f'<title>{escape(title)}</title><rect width="{width}" height="{height}" fill="{SURFACE}"/>{body}</svg>'
    )


def _text(x: float, y: float, text: str, anchor: str = "start", color: str = TEXT, size: int = 12,
          weight: str = "normal") -> str:
    return (f'<text x="{x:.1f}" y="{y:.1f}" text-anchor="{anchor}" fill="{color}" font-size="{size}" '
            f'font-weight="{weight}">{escape(text)}</text>')


def _legend(items: Sequence[Tuple[str, str, bool]], x: float, y: float, row_height: float = 18,
            swatch: str = "line") -> str:
    """Vertical legend; items are (label, colour, dashed); swatch is "line" or "box"."""
    parts = []
    for i, (label, color, dashed) in enumerate(items):
        yy = y + i * row_height
        if swatch == "box":
            parts.append(f'<rect x="{x + 6:.1f}" y="{yy - 10:.1f}" width="10" height="10" rx="2" fill="{color}"/>')
        else:
            dash = ' stroke-dasharray="5 4"' if dashed else ""
            parts.append(f'<line x1="{x:.1f}" y1="{yy - 4:.1f}" x2="{x + 22:.1f}" y2="{yy - 4:.1f}" '
                         f'stroke="{color}" stroke-width="2"{dash}/>')
        parts.append(_text(x + 30, yy, label))
    return "".join(parts)


def line_chart(series: List[Dict], x_values: Sequence[float], title: str, x_label: str, y_label: str,
               point: Optional[Dict] = None) -> str:
    """``series``: dicts with label, values, color, dashed; ``point``: one extra marker (label, x, y)."""
    w, h, left, right, top, bottom = 720, 400, 60, 260, 44, 52
    pw, ph = w - left - right, h - top - bottom
    x_max = max(max(x_values), point["x"] if point else 0) * 1.05
    sx = lambda v: left + v / x_max * pw  # noqa: E731
    sy = lambda v: top + (1 - v) * ph  # noqa: E731
    body = [_text(left, 24, title, size=14, weight="600")]
    for tick in (0, 0.2, 0.4, 0.6, 0.8, 1.0):
        body.append(f'<line x1="{left}" y1="{sy(tick):.1f}" x2="{left + pw}" y2="{sy(tick):.1f}" stroke="{GRID}"/>')
        body.append(_text(left - 8, sy(tick) + 4, f"{tick:.0%}", "end", MUTED))
    for value in x_values:
        body.append(_text(sx(value), top + ph + 18, f"{value:g}", "middle", MUTED))
    body.append(_text(left + pw / 2, h - 10, x_label, "middle", MUTED))
    body.append(f'<text x="16" y="{top + ph / 2:.1f}" fill="{MUTED}" text-anchor="middle" '
                f'transform="rotate(-90 16 {top + ph / 2:.1f})">{escape(y_label)}</text>')
    for s in series:
        pts = " ".join(f"{sx(x):.1f},{sy(y):.1f}" for x, y in zip(x_values, s["values"]))
        dash = ' stroke-dasharray="5 4"' if s.get("dashed") else ""
        body.append(f'<polyline points="{pts}" fill="none" stroke="{s["color"]}" stroke-width="2"{dash}/>')
        for x, y in zip(x_values, s["values"]):
            body.append(f'<circle cx="{sx(x):.1f}" cy="{sy(y):.1f}" r="4" fill="{s["color"]}" stroke="{SURFACE}" '
                        f'stroke-width="2"><title>{escape(s["label"])}: {y:.1%} at {x:g}</title></circle>')
    legend = [(s["label"], s["color"], bool(s.get("dashed"))) for s in series]
    if point:
        body.append(f'<rect x="{sx(point["x"]) - 6:.1f}" y="{sy(point["y"]) - 6:.1f}" width="12" height="12" '
                    f'fill="{TEXT}" transform="rotate(45 {sx(point["x"]):.1f} {sy(point["y"]):.1f})">'
                    f'<title>{escape(point["label"])}: {point["y"]:.1%} at {point["x"]:.1f}</title></rect>')
    body.append(_legend(legend, left + pw + 20, top + 10))
    if point:
        y0 = top + 10 + len(legend) * 18
        body.append(f'<rect x="{left + pw + 27:.1f}" y="{y0 - 10:.1f}" width="8" height="8" fill="{TEXT}" '
                    f'transform="rotate(45 {left + pw + 31:.1f} {y0 - 6:.1f})"/>' + _text(left + pw + 50, y0, point["label"]))
    return _svg(w, h, "".join(body), title)


def grouped_bars(groups: Sequence[str], series: List[Dict], title: str, value_label: str) -> str:
    """Horizontal grouped bars of rates (0-1); ``series``: dicts with label, values, color."""
    bar, gap, group_gap = 16, 2, 22
    left, right, top = 150, 230, 48
    group_h = len(series) * (bar + gap) + group_gap
    w = 720
    h = top + len(groups) * group_h + 36
    pw = w - left - right
    sx = lambda v: left + v * pw  # noqa: E731
    body = [_text(left - 140, 24, title, size=14, weight="600")]
    for tick in (0, 0.2, 0.4, 0.6, 0.8, 1.0):
        body.append(f'<line x1="{sx(tick):.1f}" y1="{top - 6}" x2="{sx(tick):.1f}" y2="{h - 30}" stroke="{GRID}"/>')
        body.append(_text(sx(tick), h - 14, f"{tick:.0%}", "middle", MUTED))
    for g, group in enumerate(groups):
        y0 = top + g * group_h
        body.append(_text(left - 10, y0 + len(series) * (bar + gap) / 2 + 4, group, "end"))
        for i, s in enumerate(series):
            value = s["values"][g]
            y = y0 + i * (bar + gap)
            body.append(f'<rect x="{left}" y="{y:.1f}" width="{max(value * pw, 1):.1f}" height="{bar}" rx="3" '
                        f'fill="{s["color"]}"><title>{escape(s["label"])}, {escape(group)}: {value:.1%}</title></rect>')
            body.append(_text(sx(value) + 6, y + bar - 4, f"{value:.0%}", color=TEXT, size=11))
    body.append(_legend([(s["label"], s["color"], False) for s in series], left + pw + 40, top + 10, swatch="box"))
    body.append(_text(left + pw + 40, top + 10 + len(series) * 18 + 10, value_label, color=MUTED, size=11))
    return _svg(w, h, "".join(body), title)


def confusion_chart(matrix: Sequence[Sequence[int]], labels: Sequence[str], title: str) -> str:
    """Confusion matrix; cell shade is the share of the true class (row), text is the count."""
    cell, left, top = 64, 130, 70
    n = len(labels)
    w, h = left + n * cell + 30, top + n * cell + 60
    body = [_text(16, 24, title, size=14, weight="600"),
            _text(left + n * cell / 2, top - 30, "Predicted tag", "middle", MUTED)]
    for j, label in enumerate(labels):
        body.append(_text(left + j * cell + cell / 2, top - 10, label.replace("Natural Hazard", "Hazard"),
                          "middle", MUTED, 11))
    for i, row in enumerate(matrix):
        total = max(sum(row), 1)
        body.append(_text(left - 8, top + i * cell + cell / 2 + 4, labels[i], "end", MUTED, 11))
        for j, count in enumerate(row):
            share = count / total
            alpha = 0.06 + 0.94 * share
            ink = SURFACE if share > 0.55 else TEXT
            x, y = left + j * cell, top + i * cell
            body.append(f'<rect x="{x + 1}" y="{y + 1}" width="{cell - 2}" height="{cell - 2}" rx="3" '
                        f'fill="{SERIES[0]}" fill-opacity="{alpha:.2f}"><title>true {escape(labels[i])}, predicted '
                        f'{escape(labels[j])}: {count} ({share:.0%} of row)</title></rect>')
            body.append(_text(x + cell / 2, y + cell / 2 + 4, str(count), "middle", ink, 12))
    body.append(f'<text x="18" y="{top + n * cell / 2:.1f}" fill="{MUTED}" text-anchor="middle" '
                f'transform="rotate(-90 18 {top + n * cell / 2:.1f})">True tag</text>')
    body.append(_text(left, h - 18, "Shade = share of the true tag's flags; number = flags.", color=MUTED, size=11))
    return _svg(w, h, "".join(body), title)


def calibration_chart(rows: Sequence[Dict], title: str) -> str:
    """Predicted zone probability against the observed share of zones that got a flag."""
    w, h, left, right, top, bottom = 460, 420, 60, 24, 44, 52
    pw, ph = w - left - right, h - top - bottom
    sx = lambda v: left + v * pw  # noqa: E731
    sy = lambda v: top + (1 - v) * ph  # noqa: E731
    body = [_text(left, 24, title, size=14, weight="600")]
    for tick in (0, 0.2, 0.4, 0.6, 0.8, 1.0):
        body.append(f'<line x1="{left}" y1="{sy(tick):.1f}" x2="{left + pw}" y2="{sy(tick):.1f}" stroke="{GRID}"/>')
        body.append(_text(left - 8, sy(tick) + 4, f"{tick:.0%}", "end", MUTED))
        body.append(_text(sx(tick), top + ph + 18, f"{tick:.0%}", "middle", MUTED))
    body.append(f'<line x1="{sx(0)}" y1="{sy(0)}" x2="{sx(1)}" y2="{sy(1)}" stroke="{BASELINE}" '
                f'stroke-dasharray="5 4" stroke-width="1.5"/>')
    body.append(_legend([("Zones grouped by predicted probability", SERIES[0], False),
                         ("Perfect calibration", BASELINE, True)], left + 12, top + 18))
    pts = " ".join(f"{sx(r['predicted']):.1f},{sy(r['observed']):.1f}" for r in rows)
    body.append(f'<polyline points="{pts}" fill="none" stroke="{SERIES[0]}" stroke-width="2"/>')
    for r in rows:
        body.append(f'<circle cx="{sx(r["predicted"]):.1f}" cy="{sy(r["observed"]):.1f}" r="5" fill="{SERIES[0]}" '
                    f'stroke="{SURFACE}" stroke-width="2"><title>{r["zones"]} zones: predicted {r["predicted"]:.0%}, '
                    f'observed {r["observed"]:.0%}</title></circle>')
    body.append(_text(left + pw / 2, h - 10, "Predicted zone probability", "middle", MUTED))
    body.append(f'<text x="16" y="{top + ph / 2:.1f}" fill="{MUTED}" text-anchor="middle" '
                f'transform="rotate(-90 16 {top + ph / 2:.1f})">Zones that got a flag</text>')
    return _svg(w, h, "".join(body), title)
