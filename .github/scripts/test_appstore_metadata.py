"""Self-test for appstore_metadata.py: a bad field set must produce each kind of error."""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import appstore_metadata as m  # noqa: E402

good = m.fields(pathlib.Path("APPSTORE.md").read_text(encoding="utf-8"))
assert m.check(good) == [], m.check(good)

bad = dict(good)
bad["name-en"] = "x" * 31
bad["subtitle-en"] = "Dose, weight & pen stock"
bad["keywords-en"] = "ozempic,pen,shot,shot"
bad["iap-monthly-desc-en"] = "y" * 56
bad["description-en"] = "Serum recommends a dose for you."
bad["keywords-tr"] = "retatrutid"
errors = "\n".join(m.check(bad))
for needle in ["@@name-en: 31", "brand name 'ozempic'", "'pen' is already in the name", "repeated keyword",
               "@@iap-monthly-desc-en: 56", "must mention '24 hours'", "dose recommendation", "Retatrutid"]:
    assert needle in errors, f"expected {needle!r} in:\n{errors}"
print("checker self-test passed")
