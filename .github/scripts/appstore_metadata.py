"""Check the App Store metadata fields in APPSTORE.md.

Fields sit between `@@key` and `@@`. Fails (exit 1) on any length, keyword,
subscription disclosure or medical-claim problem. See APPSTORE.md "Checking".
"""
import re
import sys

LIMITS = {
    "name": 30, "subtitle": 30, "promo": 170, "description": 4000, "keywords": 100,
    "whatsnew": 4000, "review": 4000, "group": 30,
}
IAP_NAME, IAP_DESC = 30, 55
LANGS = ("tr", "en")
# Extra storefront locales: checked when present, not required.
EXTRA_LANGS = ("en-gb", "en-au", "en-ca")
REQUIRED = [f"{k}-{lang}" for k in ("name", "subtitle", "promo", "keywords", "whatsnew", "description", "group", "review") for lang in LANGS]
REQUIRED += [f"iap-{p}-{f}-{lang}" for p in ("monthly", "yearly", "lifetime") for f in ("name", "desc") for lang in LANGS]
# Guideline 2.3.7: no other company's brand names in keywords. Molecule names are generic.
BRANDS = {"ozempic", "wegovy", "rybelsus", "mounjaro", "zepbound", "saxenda", "victoza", "trulicity", "novo", "lilly"}
# Must be stated in the description (guideline 3.1.2).
DISCLOSURE = {
    "tr": ["otomatik yenilen", "24 saat", "gizlilik", "kullanım koşulları"],
    "en": ["auto-renewable", "24 hours", "privacy policy", "terms of use"],
}
# Guideline 1.4.2: the app must not appear to recommend doses. Only negations are allowed.
DOSE_CLAIM = {
    "tr": re.compile(r"doz(u|unu|unuzu)?\s+(öner|hesapla|ayarla|belirle)(?!(mez|maz|mez,|meyiz))", re.I),
    "en": re.compile(r"(?<!not )(?<!never )(?<!doesn't )\b(recommends?|calculates?|adjusts?|suggests?)\s+(your\s+)?(a\s+)?doses?", re.I),
}


def fields(text):
    out = {}
    for m in re.finditer(r"^@@([a-z0-9-]+)\n(.*?)\n@@$", text, re.S | re.M):
        out[m.group(1)] = m.group(2)
    return out


def words(text):
    return {w for w in re.split(r"[^\wçğıöşüÇĞİÖŞÜ]+", text.lower()) if w}


def check(f):
    errors = []
    for key in REQUIRED:
        if key not in f:
            errors.append(f"missing field @@{key}")
    for key, value in f.items():
        base = key.split("-", 1)[0]
        limit = LIMITS.get(base)
        if key.startswith("iap-"):
            limit = IAP_NAME if "-name-" in key else IAP_DESC
        if limit and len(value) > limit:
            errors.append(f"@@{key}: {len(value)} characters, limit {limit}")
        if not value.strip():
            errors.append(f"@@{key}: empty")
    for lang in LANGS + tuple(l for l in EXTRA_LANGS if f"name-{l}" in f):
        kw = f.get(f"keywords-{lang}", "")
        if len(kw.encode("utf-8")) > 100:
            errors.append(f"@@keywords-{lang}: {len(kw.encode('utf-8'))} UTF-8 bytes, limit 100")
        if ", " in kw or kw.startswith(",") or kw.endswith(","):
            errors.append(f"@@keywords-{lang}: use commas without spaces")
        items = [k.strip().lower() for k in kw.split(",") if k.strip()]
        if len(items) != len(set(items)):
            errors.append(f"@@keywords-{lang}: repeated keyword")
        indexed = words(f.get(f"name-{lang}", "") + " " + f.get(f"subtitle-{lang}", ""))
        for item in items:
            if item in indexed:
                errors.append(f"@@keywords-{lang}: '{item}' is already in the name or subtitle")
            if item in BRANDS:
                errors.append(f"@@keywords-{lang}: brand name '{item}' (guideline 2.3.7)")
        if any(k in kw.lower() for k in ("retatrut",)):
            errors.append(f"@@keywords-{lang}: Retatrutid is not offered in the app")
        if lang in EXTRA_LANGS:
            for key in (f"name-{lang}", f"subtitle-{lang}"):
                m = DOSE_CLAIM["en"].search(f.get(key, ""))
                if m:
                    errors.append(f"@@{key}: reads like a dose recommendation: '{m.group(0)}' (guideline 1.4.2)")
            continue
        desc = f.get(f"description-{lang}", "").lower()
        for phrase in DISCLOSURE[lang]:
            if phrase not in desc:
                errors.append(f"@@description-{lang}: must mention '{phrase}' (guideline 3.1.2)")
        for key in (f"description-{lang}", f"promo-{lang}", f"subtitle-{lang}", f"whatsnew-{lang}"):
            m = DOSE_CLAIM[lang].search(f.get(key, ""))
            if m:
                errors.append(f"@@{key}: reads like a dose recommendation: '{m.group(0)}' (guideline 1.4.2)")
    return errors


def main(path):
    f = fields(open(path, encoding="utf-8").read())
    errors = check(f)
    for key in sorted(f):
        print(f"{key:28} {len(f[key]):5} chars")
    for e in errors:
        print(f"::error file={path}::{e}")
    print(f"{len(f)} fields, {len(errors)} problems")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "APPSTORE.md")
