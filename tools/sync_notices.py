"""Build offline notices from the repository's canonical license and credit files."""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "layout/usr/share/doc/com.kitsudo.fk3vn"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def plain(text):
    """Make our limited notice markup readable in a UIKit text view."""
    text = re.sub(r"^#{1,3} ", "", text, flags=re.MULTILINE)
    text = text.replace("**", "").replace("`", "")
    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)",
                  lambda m: m[1] + (" (" + m[2] + ")" if m[2].startswith("https://") else ""),
                  text)
    return re.sub(r"^- ", "• ", text, flags=re.MULTILINE)


def constant(name, value):
    literals = "\n".join("@" + json.dumps(line, ensure_ascii=False)
                         for line in value.splitlines(keepends=True))
    return f"static NSString *const {name} =\n{literals};\n"


def outputs():
    license_text = read("LICENSE")
    if read("Plus/LICENSE") != license_text:
        raise ValueError("Check the upstream GPL text before regenerating the copies.")
    credits = read("THIRD_PARTY_NOTICES.md").rstrip()
    offline = plain(credits)
    packaged = re.sub(r"\[([^\]]+)\]\((?!https://)[^)]+\)", r"\1", credits)
    for title, path in [("fishhook · BSD 3-Clause", "Plus/Core/fishhook/LICENSE"),
                        ("Font copyrights and SIL OFL 1.1", "Plus/OFL.txt")]:
        body = read(path).rstrip("\n")
        offline += f"\n\n{title}\n\n{body}"
        packaged += f"\n\n## {title}\n\n```text\n{body}\n```"
    yield DOC / "LICENSE", license_text
    yield DOC / "THIRD_PARTY_NOTICES.md", packaged + "\n"
    yield ROOT / "FK3VNLicense.inc", (
        constant("FKLicenseText", license_text) + "\n" + constant("FKNoticesText", offline)
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail on stale files without writing.")
    args = parser.parse_args()
    stale = []
    for path, text in outputs():
        if path.is_file() and path.read_text(encoding="utf-8") == text:
            continue
        if args.check:
            stale.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(text.encode("utf-8"))
    if stale:
        raise SystemExit("Run python3 tools/sync_notices.py to update " + ", ".join(stale))


if __name__ == "__main__":
    main()
