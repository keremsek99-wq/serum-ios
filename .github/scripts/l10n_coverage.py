"""Fail when an extracted string has no English translation.

Reads the XLIFF from `xcodebuild -exportLocalizations -exportLanguage en`.
Units whose <target> is missing, or equal to a Turkish source that contains
Turkish-only letters, are reported.
"""
import sys
import xml.etree.ElementTree as ET

NS = {"x": "urn:oasis:names:tc:xliff:document:1.2"}
TURKISH = set("çğıöşüÇĞİÖŞÜ")
# The app name is the same in every language.
SAME_IN_ALL = {"CFBundleName", "CFBundleDisplayName"}


def main(path):
    root = ET.parse(path).getroot()
    missing = []
    total = 0
    for f in root.findall("x:file", NS):
        name = f.get("original", "")
        for unit in f.iter("{urn:oasis:names:tc:xliff:document:1.2}trans-unit"):
            src = unit.find("x:source", NS)
            tgt = unit.find("x:target", NS)
            text = (src.text or "") if src is not None else ""
            if not text.strip() or unit.get("id") in SAME_IN_ALL:
                continue
            total += 1
            target = (tgt.text or "") if tgt is not None else ""
            if not target.strip() or (target == text and TURKISH & set(text)):
                missing.append((name, unit.get("id")))
    print(f"{total} strings, {len(missing)} without English")
    for name, uid in missing[:400]:
        print(f"  {name}: {uid!r}")
    sys.exit(1 if missing else 0)


main(sys.argv[1])
