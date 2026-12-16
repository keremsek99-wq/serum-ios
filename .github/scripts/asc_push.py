"""Push APPSTORE.md text and store frames to an App Store Connect version.

Usage:
  python3 asc_push.py --version 1.2 [--screenshots store/screenshots] [--primary-locale en-US] [--dry-run]

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (same secrets as testflight.yml), ASC_APP_ID.

Text: name and subtitle go to the editable App Information; promo, keywords,
What's New and description go to the version. en-GB, en-AU and en-CA take
their own name, subtitle and keywords and reuse the en text for the rest.
Screenshots: <dir>/<tr|en>/<6.9|6.5>/*.jpg, uploaded in file-name order and
replacing what the set held. en-* storefronts get the en frames.
"""
import argparse
import hashlib
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request
import json

import jwt  # PyJWT

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import appstore_metadata as meta  # noqa: E402

API = "https://api.appstoreconnect.apple.com/v1"
LOCALES = {"tr": "tr", "en": "en-US", "en-gb": "en-GB", "en-au": "en-AU", "en-ca": "en-CA"}
DISPLAY = {"6.9": "APP_IPHONE_67", "6.5": "APP_IPHONE_65"}
LIVE = {"READY_FOR_DISTRIBUTION", "READY_FOR_SALE", "REPLACED_WITH_NEW_INFO", "REPLACED_WITH_NEW_VERSION"}

DRY = False
_token = {"value": None, "at": 0}


def token():
    if not _token["value"] or time.time() - _token["at"] > 900:
        key = os.environ["ASC_KEY_P8"].replace("\\n", "\n")
        now = int(time.time())
        _token["value"] = jwt.encode(
            {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
            key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
        _token["at"] = now
    return _token["value"]


def call(method, path, body=None):
    if path.startswith("/v2/"):
        url = API[:-3] + path
    else:
        url = path if path.startswith("http") else API + path
    if DRY and method != "GET":
        print(f"  [dry-run] {method} {path} {json.dumps(body, ensure_ascii=False)[:300] if body else ''}")
        return {"data": {"id": "dry", "attributes": {}}}
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": f"Bearer {token()}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {path} -> {e.code}\n{e.read().decode()[:2000]}")


def get_all(path):
    out, url = [], path + ("&" if "?" in path else "?") + "limit=200"
    while url:
        r = call("GET", url)
        out += r.get("data", [])
        url = r.get("links", {}).get("next")
    return out


def upsert(kind, parent_rel, parent_type, parent_id, existing, locale, attrs):
    attrs = {k: v for k, v in attrs.items() if v is not None}
    row = existing.get(locale)
    if row:
        changed = {k: v for k, v in attrs.items() if row["attributes"].get(k) != v}
        if not changed:
            print(f"  {kind} {locale}: unchanged")
            return row["id"]
        print(f"  {kind} {locale}: update {sorted(changed)}")
        call("PATCH", f"/{kind}/{row['id']}", {"data": {"type": kind, "id": row["id"], "attributes": changed}})
        return row["id"]
    print(f"  {kind} {locale}: create")
    r = call("POST", f"/{kind}", {"data": {"type": kind, "attributes": {"locale": locale, **attrs},
                                           "relationships": {parent_rel: {"data": {"type": parent_type, "id": parent_id}}}}})
    # App Store Connect can drop URL fields on create; write them again.
    urls = {k: v for k, v in attrs.items() if k.endswith("Url")}
    if urls and r["data"]["id"] != "dry":
        call("PATCH", f"/{kind}/{r['data']['id']}", {"data": {"type": kind, "id": r["data"]["id"], "attributes": urls}})
    return r["data"]["id"]


def push_text(app, version, f):
    infos = get_all(f"/apps/{app}/appInfos")
    editable = [i for i in infos if (i["attributes"].get("state") or i["attributes"].get("appStoreState")) not in LIVE]
    info = (editable or infos)[0]
    print(f"App Information {info['id']} ({info['attributes'].get('state') or info['attributes'].get('appStoreState')})")
    rows = {r["attributes"]["locale"]: r for r in get_all(f"/appInfos/{info['id']}/appInfoLocalizations")}
    base = rows.get("en-US") or rows.get("tr") or next(iter(rows.values()))
    privacy = base["attributes"].get("privacyPolicyUrl")
    for key, loc in LOCALES.items():
        if f"name-{key}" not in f:
            continue
        upsert("appInfoLocalizations", "appInfo", "appInfos", info["id"], rows, loc, {
            "name": f[f"name-{key}"], "subtitle": f.get(f"subtitle-{key}"),
            "privacyPolicyUrl": None if loc in rows else privacy})

    versions = get_all(f"/apps/{app}/appStoreVersions?filter[versionString]={version}&filter[platform]=IOS")
    if not versions:
        sys.exit(f"version {version} not found in App Store Connect; create it first")
    ver = versions[0]
    print(f"Version {version} {ver['id']} ({ver['attributes'].get('appStoreState')})")
    vrows = {r["attributes"]["locale"]: r for r in get_all(f"/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")}
    vbase = vrows.get("en-US") or vrows.get("tr") or next(iter(vrows.values()))
    ids = {}
    for key, loc in LOCALES.items():
        if f"name-{key}" not in f:
            continue
        text = key if f"description-{key}" in f else key.split("-")[0]
        attrs = {"description": f[f"description-{text}"], "keywords": f[f"keywords-{key}"],
                 "promotionalText": f[f"promo-{text}"], "whatsNew": f[f"whatsnew-{text}"]}
        if loc not in vrows:
            attrs["supportUrl"] = vbase["attributes"].get("supportUrl")
            attrs["marketingUrl"] = vbase["attributes"].get("marketingUrl")
        ids[loc] = upsert("appStoreVersionLocalizations", "appStoreVersion", "appStoreVersions", ver["id"], vrows, loc, attrs)
    return ids


def push_shots(ids, root, parent="appStoreVersionLocalization"):
    """ids: locale -> id of a version localization or an experiment treatment localization."""
    plural = parent + "s"
    for loc, lid in ids.items():
        if lid == "dry":
            print(f"  {loc}: new localization, screenshots planned after creation")
            continue
        lang = "tr" if loc == "tr" else "en"
        sets = {s["attributes"]["screenshotDisplayType"]: s for s in get_all(f"/{plural}/{lid}/appScreenshotSets")}
        for size, display in DISPLAY.items():
            files = sorted(pathlib.Path(root, lang, size).glob("*.jpg"))
            if not files:
                continue
            s = sets.get(display)
            if s:
                sid = s["id"]
                for old in get_all(f"/appScreenshotSets/{sid}/appScreenshots"):
                    call("DELETE", f"/appScreenshots/{old['id']}")
            else:
                sid = call("POST", "/appScreenshotSets", {"data": {"type": "appScreenshotSets",
                           "attributes": {"screenshotDisplayType": display},
                           "relationships": {parent: {"data": {"type": plural, "id": lid}}}}})["data"]["id"]
            print(f"  {loc} {display}: {len(files)} frames")
            for p in files:
                blob = p.read_bytes()
                r = call("POST", "/appScreenshots", {"data": {"type": "appScreenshots",
                         "attributes": {"fileName": p.name, "fileSize": len(blob)},
                         "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": sid}}}}})
                if DRY:
                    continue
                for op in r["data"]["attributes"]["uploadOperations"]:
                    chunk = blob[op["offset"]:op["offset"] + op["length"]]
                    req = urllib.request.Request(op["url"], data=chunk, method=op["method"],
                                                 headers={h["name"]: h["value"] for h in op["requestHeaders"]})
                    urllib.request.urlopen(req).read()
                call("PATCH", f"/appScreenshots/{r['data']['id']}", {"data": {"type": "appScreenshots", "id": r["data"]["id"],
                     "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()}}})


def push_experiment(app, name, root, traffic, submit=False):
    """Product page optimization test: one treatment with the frames in root. Not submitted."""
    exps = [e for e in get_all(f"/apps/{app}/appStoreVersionExperimentsV2") if e["attributes"].get("name") == name]
    if exps:
        eid = exps[0]["id"]
        print(f"Experiment '{name}' {eid} ({exps[0]['attributes'].get('state')})")
    else:
        print(f"Experiment '{name}': create, {traffic}% to the treatment")
        eid = call("POST", "/v2/appStoreVersionExperiments", {"data": {"type": "appStoreVersionExperiments",
                   "attributes": {"name": name, "trafficProportion": traffic, "platform": "IOS"},
                   "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]["id"]
    treatments = get_all(f"/v2/appStoreVersionExperiments/{eid}/appStoreVersionExperimentTreatments") if eid != "dry" else []
    if treatments:
        tid = treatments[0]["id"]
    else:
        tid = call("POST", "/appStoreVersionExperimentTreatments", {"data": {"type": "appStoreVersionExperimentTreatments",
                   "attributes": {"name": "Panorama"},
                   "relationships": {"appStoreVersionExperimentV2": {"data": {"type": "appStoreVersionExperiments", "id": eid}}}}})["data"]["id"]
    rows = {r["attributes"]["locale"]: r for r in get_all(f"/appStoreVersionExperimentTreatments/{tid}/appStoreVersionExperimentTreatmentLocalizations")} if tid != "dry" else {}
    ids = {}
    for loc in LOCALES.values():
        if loc in rows:
            ids[loc] = rows[loc]["id"]
            continue
        print(f"  treatment {loc}: create")
        ids[loc] = call("POST", "/appStoreVersionExperimentTreatmentLocalizations", {"data": {
            "type": "appStoreVersionExperimentTreatmentLocalizations", "attributes": {"locale": loc},
            "relationships": {"appStoreVersionExperimentTreatment": {"data": {"type": "appStoreVersionExperimentTreatments", "id": tid}}}}})["data"]["id"]
    if root:
        push_shots(ids, root, parent="appStoreVersionExperimentTreatmentLocalization")
    if not submit:
        print("Experiment ready. Run again with --submit to send it to App Review.")
        return
    print("Submitting the experiment for review")
    sub = call("POST", "/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
               "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]["id"]
    call("POST", "/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
         "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub}},
         "appStoreVersionExperimentV2": {"data": {"type": "appStoreVersionExperiments", "id": eid}}}}})
    call("PATCH", f"/reviewSubmissions/{sub}", {"data": {"type": "reviewSubmissions", "id": sub, "attributes": {"submitted": True}}})
    print(f"  review submission {sub}: submitted. After approval, start the test in App Store Connect.")


def main():
    global DRY
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", required=True)
    ap.add_argument("--file", default="APPSTORE.md")
    ap.add_argument("--screenshots", default="")
    ap.add_argument("--primary-locale", default="")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--experiment", default="", help="name of a product page optimization test to fill instead of the version")
    ap.add_argument("--traffic", type=int, default=50)
    ap.add_argument("--submit", action="store_true", help="send the experiment to App Review")
    a = ap.parse_args()
    DRY = a.dry_run
    f = meta.fields(pathlib.Path(a.file).read_text(encoding="utf-8"))
    problems = meta.check(f)
    if problems:
        sys.exit("APPSTORE.md has problems:\n" + "\n".join(problems))
    app = os.environ["ASC_APP_ID"]
    if a.experiment:
        push_experiment(app, a.experiment, a.screenshots, a.traffic, a.submit)
        print("done")
        return
    ids = push_text(app, a.version, f)
    if a.primary_locale:
        print(f"Primary language -> {a.primary_locale}")
        call("PATCH", f"/apps/{app}", {"data": {"type": "apps", "id": app, "attributes": {"primaryLocale": a.primary_locale}}})
    if a.screenshots:
        push_shots(ids, a.screenshots)
    print("done")


if __name__ == "__main__":
    main()
