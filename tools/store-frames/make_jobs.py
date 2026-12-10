"""Build compose.py jobs from copy.json.

Usage: python3 make_jobs.py <raw_dir> <out_dir> > jobs.json
raw_dir holds <lang>/<size>/<screen>.png from the appstore-shots branch.
"""
import json, os, sys

raw, out = sys.argv[1], sys.argv[2]
copy = json.load(open(os.path.join(os.path.dirname(__file__), "copy.json"), encoding="utf-8"))
sizes = {"6.9": (1320, 2868), "6.5": (1242, 2688)}
jobs = []
for lang, rows in copy.items():
    for size, (w, h) in sizes.items():
        for i, (screen, kicker, title, sub) in enumerate(rows, 1):
            jobs.append({"w": w, "h": h, "src": f"{raw}/{lang}/{size}/{screen}.png",
                         "out": f"{out}/{lang}/{size}/{i:02d}-{screen}.jpg",
                         "kicker": kicker, "title": title, "sub": sub,
                         # First frame on lime: it is the one shown in search results and must stand out.
                         "theme": "lime" if i == 1 else "dark"})
json.dump(jobs, sys.stdout, ensure_ascii=False)
