"""Stage K37Face artifacts from three Theos build trees and a clean checkout."""
import argparse
import hashlib
import io
import plistlib
import re
import shutil
import struct
import subprocess
import tarfile
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "layout/Library/Application Support"
BUNDLES = ("FK3VN.bundle", "FK3VNPlus.bundle")
VERSION = re.search(r"^Version: (\d+\.\d+\.\d+)$", (ROOT / "control").read_text(), re.M)[1]


def require(ok, message):
    if not ok:
        raise ValueError(message)


def run(*args):
    return subprocess.check_output(args, cwd=ROOT)


def check_binary(path, mode):
    data = path.read_bytes()
    require(struct.unpack_from("<II", data) == (0xFEEDFACF, 0x0100000C), "Expected arm64 Mach-O")
    header = run("llvm-objdump", "--macho", "--private-headers", path).decode()
    require("LC_CODE_SIGNATURE" in header, "Unsigned dylib")
    require(re.search(r"(?:minos|version)\s+15\.0\b", header), "Unexpected iOS minimum")
    libs = run("llvm-objdump", "--macho", "--dylibs-used", path).decode().lower()
    if mode == "standalone":
        require("@rpath/k37face.dylib" in libs, "Wrong standalone install name")
        require(not re.search(r"substrate|substitute|roothide|libhooker|/var/jb", libs),
                "The standalone build depends on a jailbreak library")
    else:
        require(("libroothide" in libs) == (mode == "roothide"), "Wrong RootHide linkage")


def check_archive(path, files):
    with ZipFile(path) as archive:
        names = [n for n in archive.namelist() if not n.endswith("/")]
        require(sorted(names) == sorted(files), f"Unexpected files in {path.name}")
        for name, source in files.items():
            require(archive.read(name) == source.read_bytes(), f"Archive mismatch for {name}")


def trollfools(dylib, dest):
    files = {"K37Face.dylib": dylib}
    with ZipFile(dest, "w", ZIP_DEFLATED, compresslevel=9) as archive:
        archive.write(dylib, "K37Face.dylib")
        for name in BUNDLES:
            folder = SUPPORT / name
            meta = plistlib.loads((folder / "Info.plist").read_bytes())
            require(meta["CFBundleVersion"] == meta["CFBundleShortVersionString"] == VERSION,
                    f"Version mismatch in {name}")
            archive.write(folder, name + "/")
            for item in sorted(folder.rglob("*")):
                require(not item.is_symlink() and not item.name.startswith("."), f"Unexpected {item}")
                rel = item.relative_to(SUPPORT).as_posix()
                archive.write(item, rel)
                if item.is_file():
                    files[rel] = item
    check_archive(dest, files)
    print(f"{dest.name} verified with {len(files)} files")


def package_deb(builds, out, scheme, arch, prefix, title):
    deb = builds / scheme / "packages" / f"com.kitsudo.fk3vn_{VERSION}_{arch}.deb"
    for field, expected in (("Package", "com.kitsudo.fk3vn"), ("Version", VERSION), ("Architecture", arch)):
        require(run("dpkg-deb", "-f", deb, field).decode().strip() == expected, f"Wrong {field}")
    payload = run("dpkg-deb", "--fsys-tarfile", deb)
    with tarfile.open(fileobj=io.BytesIO(payload)) as package, tempfile.TemporaryDirectory() as scratch:
        entries = {p.name.removeprefix("./"): p for p in package if p.isfile()}
        lib = prefix + "Library/"
        injection = lib + "MobileSubstrate/DynamicLibraries/K37Face"
        require([p for p in entries if p.endswith(".dylib")] == [injection + ".dylib"], "Unexpected dylibs")
        def read(name):
            return package.extractfile(entries[name]).read()
        require(plistlib.loads(read(injection + ".plist"))["Filter"]["Bundles"] == ["com.facebook.Facebook"],
                "Wrong bundle filter")
        for item in SUPPORT.rglob("*"):
            if item.is_file():
                require(lib + "Application Support/" + item.relative_to(SUPPORT).as_posix() in entries,
                        f"Missing {item}")
        for item in (ROOT / "layout/usr/share/doc").rglob("*"):
            if item.is_file():
                require(read(prefix + item.relative_to(ROOT / "layout").as_posix()) == item.read_bytes(),
                        f"Incorrect documentation in {scheme}")
        binary = Path(scratch) / "K37Face.dylib"
        binary.write_bytes(read(injection + ".dylib"))
        check_binary(binary, scheme)
    shutil.copyfile(deb, out / f"K37Face-{VERSION}-{title}.deb")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("builds", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    builds, out = args.builds.resolve(), args.out.resolve()
    require(not run("git", "status", "--porcelain"), "Package from a clean Git checkout")
    out.mkdir(parents=True, exist_ok=False)
    dylib = out / "K37Face.dylib"
    shutil.copyfile(builds / "standalone/.theos/obj/K37Face.dylib", dylib)
    check_binary(dylib, "standalone")
    trollfools(dylib, out / f"K37Face-v{VERSION}-TrollFools.zip")
    package_deb(builds, out, "rootless", "iphoneos-arm64", "var/jb/", "Rootless")
    package_deb(builds, out, "roothide", "iphoneos-arm64e", "", "RootHide")
    source = out / f"K37Face-{VERSION}-Source.zip"
    run("git", "archive", "--format=zip", "--prefix=K37Face/", "-o", source, "HEAD")
    paths = run("git", "ls-files", "-z").decode().split("\0")
    check_archive(source, {"K37Face/" + p: ROOT / p for p in paths if p})
    hashes = [f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n" for p in sorted(out.iterdir())]
    require(len(hashes) == 5, "Incomplete release")
    (out / "SHA256SUMS-release.txt").write_text("".join(hashes))


if __name__ == "__main__":
    main()
