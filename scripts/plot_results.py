#!/usr/bin/env python3
"""Plot Gray vs Binary pointer-skew CDC experiment from results/cdc_exp.log (stdlib only)."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOG = ROOT / "results" / "cdc_exp.log"
OUT = ROOT / "docs" / "cdc_skew_exp.svg"

SANS = "Inter, 'Segoe UI', Helvetica, Arial, sans-serif"
MONO = "'JetBrains Mono', Consolas, Menlo, monospace"
INK, SUB, MUTED, RULE = "#0F172A", "#475569", "#94A3B8", "#E2E8F0"
BLUE, AMBER = "#1D4ED8", "#B45309"


def load_log():
    gray, binary = [], []
    for line in LOG.read_text(encoding="utf-8").splitlines():
        m = re.match(r"(gray|binary)\s+(\d+)\s+(\d+)/(\d+)\s+ok\s+(\d+)/(\d+)\s+ok", line)
        if m:
            kind, s_ns = m.group(1), int(m.group(2)) / 1000.0
            po, da = int(m.group(3)), int(m.group(5))
            (gray if kind == "gray" else binary).append((s_ns, po, da))
    return gray, binary


def panel(out, x0, pw, title, gray, binary, idx):
    y0, y1 = 96, 258
    px0, px1 = x0 + 44, x0 + pw - 16
    X = lambda s: px0 + (s / 20.0) * (px1 - px0)
    Y = lambda v: y1 - (v / 30.0) * (y1 - y0)

    out.append(f'<rect x="{x0}" y="66" width="{pw}" height="232" rx="8" fill="#FFFFFF" stroke="{RULE}" stroke-width="1"/>')
    out.append(f'<text x="{x0+16}" y="84" font-family="{SANS}" font-size="11.5" font-weight="600" fill="{INK}">{title}</text>')
    for v in (0, 10, 20, 30):
        yy = Y(v)
        out.append(f'<line x1="{px0}" y1="{yy:.1f}" x2="{px1}" y2="{yy:.1f}" stroke="{RULE}" stroke-width="0.9"/>')
        out.append(f'<text x="{px0-6}" y="{yy+3.5:.1f}" font-family="{MONO}" font-size="9" fill="{SUB}" text-anchor="end">{v}</text>')
    # T_wr = 10 ns vertical limit line (label right of the line, clear of both curves)
    xt = X(10.0)
    out.append(f'<line x1="{xt:.1f}" y1="{y0}" x2="{xt:.1f}" y2="{y1}" stroke="{SUB}" stroke-width="1.1" stroke-dasharray="4,3"/>')
    out.append(f'<text x="{xt+5:.1f}" y="{Y(4):.1f}" font-family="{MONO}" font-size="9" fill="{SUB}">T_wr</text>')
    for s in (0, 3, 6, 9, 12, 15, 20):
        xx = X(s)
        out.append(f'<line x1="{xx:.1f}" y1="{y1}" x2="{xx:.1f}" y2="{y1+4}" stroke="{SUB}" stroke-width="1"/>')
        out.append(f'<text x="{xx:.1f}" y="{y1+16}" font-family="{MONO}" font-size="8.8" fill="{SUB}" text-anchor="middle">{s}</text>')
    out.append(f'<line x1="{px0}" y1="{y1}" x2="{px1}" y2="{y1}" stroke="{SUB}" stroke-width="1.1"/>')
    out.append(f'<line x1="{px0}" y1="{y0}" x2="{px0}" y2="{y1}" stroke="{SUB}" stroke-width="1.1"/>')

    gb = " ".join(f"{X(r[0]):.1f},{Y(r[idx]):.1f}" for r in binary)
    gg = " ".join(f"{X(r[0]):.1f},{Y(r[idx]):.1f}" for r in gray)
    out.append(f'<polyline points="{gb}" fill="none" stroke="{AMBER}" stroke-width="2.1" stroke-dasharray="5,3"/>')
    out.append(f'<polyline points="{gg}" fill="none" stroke="{BLUE}" stroke-width="2.3"/>')
    for r in binary:
        out.append(f'<rect x="{X(r[0])-2.8:.1f}" y="{Y(r[idx])-2.8:.1f}" width="5.6" height="5.6" fill="{AMBER}"/>')
    for r in gray:
        out.append(f'<circle cx="{X(r[0]):.1f}" cy="{Y(r[idx]):.1f}" r="3.1" fill="{BLUE}"/>')
    out.append(f'<text x="{(px0+px1)/2:.1f}" y="{y1+31}" font-family="{SANS}" font-size="9.5" fill="{SUB}" text-anchor="middle">Max per-bit skew (ns)</text>')


def main():
    gray, binary = load_log()
    assert gray and binary, "No rows found in cdc_exp.log"
    W, H = 780, 340
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
        f'<rect width="{W}" height="{H}" fill="#FFFFFF"/>',
        f'<text x="28" y="28" font-family="{SANS}" font-size="15" font-weight="bold" fill="{INK}">CDC Pointer-Skew Experiment: Gray vs Binary (30 seeds / point)</text>',
        f'<text x="28" y="46" font-family="{SANS}" font-size="10.5" fill="{SUB}">Source: results/cdc_exp.log  ·  wr_clk = 10 ns, rd_clk = 6..25 ns</text>',
        f'<line x1="28" y1="56" x2="{W-28}" y2="56" stroke="{RULE}" stroke-width="1"/>',
    ]
    panel(out, 28, 354, "(a) Pointer check (seeds ok / 30)", gray, binary, 1)
    panel(out, 398, 354, "(b) Data check (seeds ok / 30)", gray, binary, 2)
    yl = 320
    out.append(f'<line x1="170" y1="{yl-3}" x2="196" y2="{yl-3}" stroke="{BLUE}" stroke-width="2.3"/>')
    out.append(f'<circle cx="183" cy="{yl-3}" r="3.1" fill="{BLUE}"/>')
    out.append(f'<text x="204" y="{yl+1}" font-family="{SANS}" font-size="10" font-weight="600" fill="{BLUE}">Gray pointers (GRAY = 1)</text>')
    out.append(f'<line x1="395" y1="{yl-3}" x2="421" y2="{yl-3}" stroke="{AMBER}" stroke-width="2.1" stroke-dasharray="5,3"/>')
    out.append(f'<rect x="405.2" y="{yl-5.8}" width="5.6" height="5.6" fill="{AMBER}"/>')
    out.append(f'<text x="429" y="{yl+1}" font-family="{SANS}" font-size="10" fill="{AMBER}" font-weight="600">Binary pointers (GRAY = 0, buggy)</text>')
    out.append('</svg>\n')
    OUT.write_text("\n".join(out), encoding="utf-8")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
