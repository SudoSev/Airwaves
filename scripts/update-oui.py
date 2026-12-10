#!/usr/bin/env python3
"""Refresh Airwaves/Resources/oui.tsv from the IEEE MA-L registry.

Usage: python3 scripts/update-oui.py [path/to/oui.csv]
Without a path it downloads https://standards-oui.ieee.org/oui/oui.csv.
Output: one "AABBCC<TAB>Vendor" line per prefix, sorted, with legal suffixes trimmed.
"""
import csv
import io
import pathlib
import re
import sys
import urllib.request

URL = "https://standards-oui.ieee.org/oui/oui.csv"
OUT = pathlib.Path(__file__).resolve().parent.parent / "Airwaves" / "Resources" / "oui.tsv"
SUFFIX = re.compile(
    r"[,.\s]+(inc|incorporated|corp|corporation|co|company|ltd|limited|llc|l\.l\.c|gmbh|ag|sa|s\.a|bv|b\.v|nv|ab|oy|plc|pty|srl|s\.r\.l|kg|kk|spa|s\.p\.a|as|a/s)\.?$",
    re.IGNORECASE,
)


def clean(name: str) -> str:
    name = " ".join(name.split())
    previous = None
    while previous != name:  # strip stacked suffixes like "Co., Ltd."
        previous = name
        name = SUFFIX.sub("", name).rstrip(" ,.")
    return name


def main() -> None:
    if len(sys.argv) > 1:
        text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
    else:
        request = urllib.request.Request(URL, headers={"User-Agent": "Airwaves-build/1.0"})
        text = urllib.request.urlopen(request, timeout=120).read().decode("utf-8")
    rows = {}
    for row in csv.DictReader(io.StringIO(text)):
        prefix = row["Assignment"].strip().upper()
        name = clean(row["Organization Name"])
        if re.fullmatch(r"[0-9A-F]{6}", prefix) and name:
            rows[prefix] = name
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("".join(f"{p}\t{n}\n" for p, n in sorted(rows.items())), encoding="utf-8")
    print(f"wrote {len(rows)} prefixes to {OUT}")


if __name__ == "__main__":
    main()
