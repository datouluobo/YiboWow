"""Static guard for Core target-specific data (A7).

Fails when:
  * a shared YiboCore file (not under Mists/, Forever/, Retail/) contains a
    profession skill-line ID that is target data (archaeology 794, first aid
    129, fishing 356, cooking 185) or a primary profession ID;
  * two target data files are byte-identical copies (Fields.lua / Target.lua),
    which is how Forever inherited MoP archaeology;
  * the old copy-pasted archive allowlist (`archiveFields`) returns.

Run: python Tools/Check-TargetFeatures.py   (exit code 1 on findings)
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
CORE = ROOT / "YiboCore"
TARGETS = ("Mists", "Forever", "Retail")
SKIP_DIRS = {"Libs", "Docs", "_NonRelease", "Locales", "Media", *TARGETS}
PROFESSION_IDS = {794, 129, 356, 185, 171, 164, 333, 202, 182, 773, 755, 165, 197, 186, 393}
ID_PATTERN = re.compile(r"(?<![\w.#])(\d{3})(?![\w.])")


def strip_comments(text: str) -> str:
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    return re.sub(r"--[^\n]*", "", text)


def shared_files():
    for path in sorted(CORE.rglob("*.lua")):
        if SKIP_DIRS.intersection(path.relative_to(CORE).parts[:-1]):
            continue
        yield path


def main() -> int:
    findings = []
    for path in shared_files():
        code = strip_comments(path.read_text(encoding="utf-8", errors="replace"))
        for number, line in enumerate(code.splitlines(), 1):
            if "skillLine" not in line and "Profession" not in line and "profession" not in line:
                continue
            for match in ID_PATTERN.finditer(line):
                if int(match.group(1)) in PROFESSION_IDS:
                    findings.append(f"{path.relative_to(ROOT)}:{number}: profession ID {match.group(1)} in shared Core code; declare it in <Target>/Fields.lua")
        if re.search(r"_private\.archiveFields\b", code):
            findings.append(f"{path.relative_to(ROOT)}: uses the removed per-target archiveFields allowlist; use field `requires` + target features")
    for name in ("Fields.lua", "Target.lua", "Metadata.lua"):
        seen = {}
        for target in TARGETS:
            path = CORE / target / name
            if not path.exists():
                continue
            body = path.read_bytes()
            if body in seen:
                findings.append(f"YiboCore/{target}/{name} is an identical copy of YiboCore/{seen[body]}/{name}")
            seen[body] = target
    for target in TARGETS:
        path = CORE / target / "Target.lua"
        if path.exists() and "features = {" not in path.read_text(encoding="utf-8"):
            findings.append(f"YiboCore/{target}/Target.lua declares no `features` table (target-features:1)")
    for line in findings:
        print("FAIL", line)
    print(f"Check-TargetFeatures: {len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
