"""Structural clock-domain-crossing check on a flattened Yosys JSON netlist (1-bit cells).

For every flip-flop, walk back from its data / enable / synchronous-reset pins through the logic to the flip-flops that
drive it. A path whose two ends use different clocks is a crossing, reported as one of:
  SYNC  flip-flop -> flip-flop with no logic, and the receiver feeds only one more flip-flop of the same clock
  MEM   from a register of the FIFO memory (name contains MEM_NAME): safe only because of the full / empty protocol
  BAD   everything else
Asynchronous reset pins are listed too. The raw reset port may drive only the two flip-flops of a reset synchronizer; every
other reset pin must come, without logic, from the second flip-flop of the synchronizer of its own clock.
scripts/cdc_selftest.sh shows that each of these rules can fail.
What it cannot see: whether a multi-bit bus is Gray coded, wire skew, metastability, or the FIFO protocol.
"""
import collections
import json
import re
import sys

MEM_NAME = ".mem["
net = json.load(open(sys.argv[1], encoding="utf-8"))["modules"][sys.argv[2]]

names, ports = {}, {}
for name, n in net["netnames"].items():
    for i, b in enumerate(n["bits"]):
        full = f"{name}[{i}]" if len(n["bits"]) > 1 else name
        if b not in names or n.get("hide_name", 0) == 0 and (names[b].startswith("$") or len(full) < len(names[b])):
            names[b] = full
for name, p in net["ports"].items():
    if p["direction"] == "input":
        for b in p["bits"]:
            ports[b] = name

driver, loads, ffs = {}, collections.defaultdict(list), {}
for cname, c in net["cells"].items():
    is_ff = "FF" in c["type"].upper()
    for pin, bits in c["connections"].items():
        for b in bits:
            if c["port_directions"][pin] == "output":
                driver[b] = cname
            else:
                loads[b].append((cname, pin))
    if is_ff:
        ffs[cname] = c


def sources(bit, seen):
    """Flip-flops and input ports that reach `bit`; second value: True when logic lies in between."""
    out, stack = [], [(bit, False)]
    while stack:
        b, logic = stack.pop()
        if b in seen or isinstance(b, str):
            continue
        seen.add(b)
        cell = driver.get(b)
        if cell is None:
            out.append(("port", ports.get(b, names.get(b, "?")), logic))
        elif cell in ffs:
            out.append(("ff", cell, logic))
        else:
            c = net["cells"][cell]
            stack += [(x, True) for p, bits in c["connections"].items() if c["port_directions"][p] == "input" for x in bits]
    return out


def clk(cell):
    return names[ffs[cell]["connections"]["C"][0]].split(".")[-1] if ffs[cell]["connections"]["C"][0] not in ports \
        else ports[ffs[cell]["connections"]["C"][0]]


def qname(cell):
    return names[ffs[cell]["connections"]["Q"][0]]


def bus(name):
    return re.sub(r"(\[\d+\])$", "", name)


def async_pin(cell):
    """Asynchronous set/reset pin of a Yosys flip-flop cell, or None ($_SDFF* resets are synchronous data)."""
    t = ffs[cell]["type"]
    return "R" if "R" in ffs[cell]["connections"] and not t.startswith("$_SDFF") else None


def rst_stage(cell):
    """Position in a reset synchronizer: 1 = D tied to 1, 2 = D straight from a stage-1 flip-flop of the same clock, else 0."""
    d = ffs[cell]["connections"]["D"][0]
    if d == "1":
        return 1
    prev = driver.get(d)
    return 2 if prev in ffs and ffs[prev]["connections"]["D"][0] == "1" and clk(prev) == clk(cell) else 0


groups, resets = collections.OrderedDict(), collections.OrderedDict()
for cell in sorted(ffs, key=qname):
    pins = ffs[cell]["connections"]
    apin = async_pin(cell)
    for pin, bits in pins.items():
        if pin in ("C", "Q"):
            continue
        for kind, src, logic in sources(bits[0], set()):
            if pin == apin:
                origin = src if kind == "port" else qname(src)
                ok = rst_stage(cell) > 0 if kind == "port" else rst_stage(src) == 2 and clk(src) == clk(cell)
                key = (origin, clk(cell), ok and not logic)
                resets[key] = resets.get(key, 0) + 1
                continue
            if kind == "port" or clk(src) == clk(cell):
                continue
            q_loads = loads[pins["Q"][0]]
            two_ff = (len(q_loads) == 1 and q_loads[0][0] in ffs and q_loads[0][1] == "D"
                      and clk(q_loads[0][0]) == clk(cell))
            if MEM_NAME in qname(src):
                verdict, s = "MEM", bus(qname(src)).split("[")[0]
            elif not logic and pin == "D" and two_ff:
                verdict, s = "SYNC", bus(qname(src))
            else:
                verdict, s = "BAD", bus(qname(src)) + (" (through logic)" if logic else "")
            key = (verdict, s, clk(src), bus(qname(cell)), clk(cell))
            groups.setdefault(key, set()).add(cell)

print(f"{'verdict':8}{'from':34}{'clock':9}{'to':30}{'clock':9}bits")
for (v, s, c1, d, c2), cells in sorted(groups.items()):
    note = "   <- multi-bit: must be Gray coded, check by review" if v == "SYNC" and len(cells) > 1 else ""
    print(f"{v:8}{s:34}{c1:9}{d:30}{c2:9}{len(cells)}{note}")
print()
for (origin, c, ok), n in sorted(resets.items()):
    print(f"{'RESET' if ok else 'BAD':8}{origin:34}{'':9}{'asynchronous reset pins':30}{c:9}{n}")
bad = sum(v == "BAD" for v, *_ in groups) + sum(not ok for *_, ok in resets)
print(f"\n== {len(ffs)} flip-flops, {len(groups)} crossing groups, {bad} BAD ==")
sys.exit(1 if bad or not groups else 0)
