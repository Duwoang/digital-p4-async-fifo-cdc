"""Merge Verilator coverage.dat files and print one line per `cover property` label."""
import re
import sys

hits = {}
for path in sys.argv[1:]:
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.match(r"C '(.*)' (\d+)$", line.rstrip("\n"))
            if not m:
                continue
            fields = dict(p.split("\x02", 1) for p in m.group(1).split("\x01") if "\x02" in p)
            if not fields.get("page", "").startswith("v_user"):
                continue
            # hierarchy "TOP.tb.dut.u_sva.c_full" -> group by checker file + label
            key = (fields.get("f", "?").split("/")[-1], fields.get("h", "?").split(".")[-1])
            hits[key] = hits.get(key, 0) + int(m.group(2))
for (src, label), n in sorted(hits.items()):
    print(f"{'HIT ' if n else 'MISS'} {src:28} {label:32} {n}")
missed = sum(1 for n in hits.values() if n == 0)
print(f"== functional coverage: {len(hits) - missed}/{len(hits)} cover points hit ==")
sys.exit(1 if missed or not hits else 0)
