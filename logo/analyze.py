#!/usr/bin/env python3
"""Analyze an ASCII art render: report ink regions per row-band."""
import sys, re

def load(path):
    rows = []
    for line in open(path):
        line = line.rstrip("\n")
        if line.startswith("0") and not "##" in line[:20] and len(line) > 100:
            continue
        if set(line.strip()) <= set("v "):
            continue
        if not line.strip():
            continue
        rows.append(line)
    return rows

def ink_spans(row):
    spans = []
    start = None
    for i, ch in enumerate(row):
        if ch == "#":
            if start is None:
                start = i
        else:
            if start is not None:
                spans.append((start, i))
                start = None
    if start is not None:
        spans.append((start, len(row)))
    return spans

def main():
    rows = load(sys.argv[1])
    print(f"rows: {len(rows)}")
    prev = None
    for r, row in enumerate(rows):
        spans = ink_spans(row)
        if spans != prev:
            label = "; ".join(f"[{a}-{b}]" for a, b in spans)
            print(f"r{r:3d} x{len(row):3d}  {label}")
        prev = spans

main()
