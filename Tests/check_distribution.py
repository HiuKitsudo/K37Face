"""Check the wordmark defaults and the two standalone resource paths."""
from pathlib import Path
import plistlib
import re

root = Path(__file__).resolve().parents[1]


def read(name):
    return (root / name).read_text(encoding="utf-8")


version = re.search(r"^Version: ([0-9.]+)$", read("control"), re.M)[1]
assert plistlib.loads((root / "K37Face.plist").read_bytes()) == {"Filter": {"Bundles": ["com.facebook.Facebook"]}}
assert '#define K37_DEFAULT_WORDMARK @"K37Face"' in read("Plus/Core/FBPlus.h")
wordmark = read("Plus/Features/AppChrome/LEMWordmark.xm")
assert "saved.length ? saved : K37_DEFAULT_WORDMARK" in wordmark
assert "stringByTrimmingCharactersInSet" in wordmark
assert "FBPInitWordmark();" in read("Plus/Core/FK3VNEntry.mm")
assert read("FK3VNSettingsViewController.mm").count("K37_DEFAULT_WORDMARK") >= 2
support = root / "layout/Library/Application Support"
embedded = read("FK3VNEmbedded.inc")
for item in (support / "FK3VN.bundle").glob("*.lproj/Localizable.strings"):
    hint = re.search(r'^"n_logotext_desc" = "(.+)";', item.read_text(), re.M)[1]
    assert "K37Face" in hint and hint in embedded, item
for name, source in (("FK3VN.bundle", "FK3VNL10n.m"), ("FK3VNPlus.bundle", "Plus/Core/FBPResources.m")):
    meta = plistlib.loads((support / name / "Info.plist").read_bytes())
    loader = read(source)
    assert name in loader and meta["CFBundleIdentifier"] in loader
    assert "K37StandaloneResources(" in loader
    assert meta["CFBundleVersion"] == version
helper = read("Plus/Core/K37StandaloneResources.h")
assert "FBP_VERSION" in helper and "return NSBundle.mainBundle" in helper
filename = f"K37Face-v{version}-TrollFools.zip"
assert filename in read("README.md") and filename in read(f"releases/v{version}.md")
print("Wordmark, resource identifiers, embedded language hints and distribution names passed.")
