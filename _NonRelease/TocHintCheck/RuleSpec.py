"""Negative cases for the missing-target hint exemption in Tools/Check-Localization.py.

Run from the workspace root:  python _NonRelease/TocHintCheck/RuleSpec.py
The exemption must hold for the template and must be refused when the file
gains business logic, a third language, a different shape, or when a target
TOC loads it / the default TOC loads anything else. Offline only.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('checker', ROOT / 'Tools/Check-Localization.py')
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

passed = failed = 0


def check(condition, label):
    global passed, failed
    if condition:
        passed += 1
    else:
        failed += 1
        print('FAIL', label)


def code_of(relative):
    source = (ROOT / relative).read_text(encoding='utf-8')
    return checker.TOKEN.sub(lambda m: ' ' * len(m[0]) if m[0].startswith('--') else m[0], source)


hints = sorted(p.relative_to(ROOT).as_posix() for p in ROOT.glob('Yibo*/Common/TocHint.lua'))
check(len(hints) == 15, f'15 hint files found ({len(hints)})')
for relative in hints:
    exempt, _ = checker.toc_hint_status(relative, code_of(relative))
    check(exempt, relative + ' exempt by rule')

path = 'YiboRoster/Common/TocHint.lua'
code = code_of(path)
mutations = {
    'business logic appended': code + '\nYiboRosterDB = {}\n',
    'frame created': code.replace('local locale', 'CreateFrame("Frame")\nlocal locale'),
    'third language': code.replace('    en = ', '    fr = "x",\n    en = '),
    'different selection': code.replace('"zhTW"', '"koKR"'),
    'second message': code + '\nif DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("x") end\n',
}
for label, mutated in mutations.items():
    check(not checker.toc_hint_status(path, mutated)[0], 'refused: ' + label)
check(checker.toc_hint_status('YiboRoster/Forever/Data.lua', code) == (False, ''), 'other paths are not hints')

original = checker.toc_lua
checker.toc_lua = lambda toc: original(toc) + (['Common/TocHint.lua'] if toc.name == 'YiboRoster_Forever.toc' else [])
check(not checker.toc_hint_status(path, code)[0], 'refused: a target TOC loads the hint')
checker.toc_lua = lambda toc: original(toc) + (['Forever/Data.lua'] if toc.name == 'YiboRoster.toc' else [])
check(not checker.toc_hint_status(path, code)[0], 'refused: default TOC loads more than the hint')
checker.toc_lua = original

print(f'TocHint rule: {passed} passed, {failed} failed')
raise SystemExit(1 if failed else 0)
