import argparse
import re
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZipFile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--builds", default=Path("Builds"), type=Path)
    args = parser.parse_args()
    builds = args.builds.resolve()
    previous = [
        builds / "Archive/YiboBeastPaths/YiboBeastPaths-universal-v1.9.1-curseforge.zip",
        builds / "YiboBeastPaths-universal-v1.11.0-curseforge.zip",
    ]
    spec = Path(__file__).with_name("RouteTransitionSpec.lua").resolve()
    old = "YiboBeastPaths"
    new = "YiboHunterPets"

    with tempfile.TemporaryDirectory(prefix="yibo-route-transition-") as temp:
        root = Path(temp)
        baseline = root / "baseline"
        with ZipFile(previous[-1]) as archive:
            archive.extractall(baseline)
        for target, suffix, other, interface in [
            ("Mists", "Mists", "Retail", 50504),
            ("Retail", "Mainline", "Mists", 120107),
        ]:
            package = builds / f"{new}-{target.lower()}-v2.1.0-curseforge.zip"
            with ZipFile(package) as archive:
                names = set(archive.namelist())
                assert {name.split("/")[0] for name in names} == {new, old}
                assert {name for name in names if name.startswith(f"{old}/")} == {
                    f"{old}/Bridge.lua", f"{old}/{old}.toc", f"{old}/{old}_{suffix}.toc",
                }
                assert {name for name in names if name.endswith(".toc")} == {
                    f"{new}/{new}.toc", f"{old}/{old}.toc", f"{old}/{old}_{suffix}.toc",
                }
                assert not any(f"/{other}/" in name or "/Forever/" in name or "/_NonRelease/" in name
                               or re.search(r"/Media/v\d+/", name) for name in names)
                manifest = archive.read(f"{new}/{new}.toc").decode()
                assert f"## Interface: {interface}" in manifest
                for name in names:
                    if name.endswith(".lua"):
                        lua = archive.read(name).decode("utf-8-sig")
                        for asset in re.findall(r'Interface\\\\AddOns\\\\YiboHunterPets\\\\([^"]+)', lua):
                            assert f"{new}/{asset.replace(chr(92) * 2, '/')}.tga" in names
                for old_package in previous:
                    install = root / f"{target}-{old_package.stem}"
                    with ZipFile(old_package) as old_zip:
                        old_zip.extractall(install)
                    archive.extractall(install)
                    bridge = install / old / f"{old}_{suffix}.toc"
                    assert bridge.read_bytes() == (install / old / f"{old}.toc").read_bytes()
                    assert [line for line in bridge.read_text(encoding="utf-8").splitlines()
                            if line and not line.startswith("#")] == ["Bridge.lua"]
                    assert (install / old / "Core.lua").is_file()
                    subprocess.run(["lua", str(spec), str(install), str(baseline), target], check=True)
                    print(f"{target}: retained-file overlay on {old_package.name} passed", flush=True)

    with ZipFile(builds / f"{new}-forever-v1.0.2-curseforge.zip") as archive:
        names = archive.namelist()
        assert {name.split("/")[0] for name in names} == {new}
        assert [name for name in names if name.endswith(".toc")] == [f"{new}/{new}.toc"]
        assert not any(re.search(r"/(Assets|Libs|Mists|Retail|Paths|Stable|Maintenance|Transition)/", name)
                       for name in names)
    print("Forever: single-root, no route or transition files")


if __name__ == "__main__":
    main()
