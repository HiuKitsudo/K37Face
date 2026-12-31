"""Check the English project notices, offline copies and actual bundled font credits."""
import base64
import json
from pathlib import Path
import re
import subprocess
import sys
import zlib

root = Path(__file__).resolve().parents[1]


def read(path):
    return (root / path).read_text(encoding="utf-8")


subprocess.run([sys.executable, str(root / "tools/sync_notices.py"), "--check"], check=True)
readme = read("README.md")
credits = read("THIRD_PARTY_NOTICES.md")
legal = read("FK3VNLicense.inc")
security = read("SECURITY.md")
assert read("LICENSE") == read("Plus/LICENSE")
assert "GNU GENERAL PUBLIC LICENSE" in read("LICENSE")
assert "Version 3, 29 June 2007" in read("LICENSE")
assert "K37Face/security/advisories" in security and "https://t.me/Kitsudo" in security
for name in ("LICENSE", "THIRD_PARTY_NOTICES.md", "SECURITY.md", "Plus/OFL.txt", "Plus/Core/fishhook/LICENSE"):
    assert f"]({name})" in readme, name
for item in ("S. SHAJON", "Kitsudo", "LEM Mod", "31 December 2026",
             "github.com/shajon-dev/Facebook-Plus", "github.com/vclbeanh-hash/LEM-Facebook"):
    assert item in credits and item in legal, item
for term in ("Copyright (c) 2013, Facebook, Inc.", "SIL OPEN FONT LICENSE Version 1.1"):
    assert term in legal
strings = root / "layout/Library/Application Support/FK3VN.bundle"
for path in strings.glob("*.lproj/Localizable.strings"):
    text = path.read_text(encoding="utf-8")
    for key, names in (("fk_thanks_note", ("Kitsudo", "SHAJON", "LEM", "2026")), ("license_hint", ("K37Face", "GPLv3"))):
        value = re.search(r'^"' + key + r'" = (".*");$', text, re.M)
        assert value and all(n in json.loads(value[1]) for n in names), path

# Treat embedded fonts as separate redistributable assets, including in the dylib.
assets = read("Plus/Core/FBPEmbeddedAssets.inc")
fonts = re.findall(r'@"([^"]+\.(?:ttf|otf|ttc))": @"([^"]+)"', assets, re.I)
assert fonts, "No embedded fonts detected"
notices = read("Plus/OFL.txt")
for name, data in fonts:
    raw = zlib.decompress(base64.b64decode(data, validate=True), -zlib.MAX_WBITS)
    assert "SIL Open Font License".encode("utf-16be") in raw, name
    assert any(line.encode("utf-16be") in raw for line in notices.splitlines()
               if line.startswith("Copyright")), name
print(f"GPL, fishhook, menu and package notices checked for {len(fonts)} bundled fonts.")
