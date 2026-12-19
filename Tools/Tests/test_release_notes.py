"""Unit tests for Tools/ReleaseNotes.py. Run: python -m unittest discover -s Tools/Tests"""
from __future__ import annotations

import contextlib
import io
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import ReleaseNotes  # noqa: E402

ADDON = 'YiboFixture'

VALID = """\
format: 1
addon: YiboFixture
releases:
  - date: 2026-12-22
    versions:
      Mists: 1.10.0-api1
  - date: 2026-12-21
    versions:
      Mists: 1.9.2-api1
      Forever: 0.8.2-api1
    fixed:
      - zh: 修复只在熊猫人之谜出现的问题。
        en: Fixed a problem that only happened on Mists.
        targets: [Mists]
  - date: 2026-12-20
    versions:
      Mists: 1.9.1-api1
      Forever: 0.8.1-api1
    notice:
      zh: 需要 YiboCore 1.28.0 或更高版本。
      en: Requires YiboCore 1.28.0 or later.
    added:
      - zh: 邮件即将过期时，会在行动中心提醒。
        en: "The Action Hub now reminds you about \\"expiring\\" mail."
    improved: []
    fixed:
      - zh: 修复背包没有空格时，可以堆叠的附件也无法收取的问题。
        en: Fixed stackable attachments not being collectable with full bags.
"""


def release(version: str, item: bool = True, date: str = '2026-12-01') -> str:
    text = f'  - date: {date}\n    versions:\n      Mists: {version}\n'
    if item:
        text += f'    added:\n      - zh: 版本 {version} 的新内容。\n        en: New content in {version}.\n'
    return text


class Fixture:
    def __init__(self, text: str):
        self.temp = tempfile.mkdtemp(prefix='yibo-release-notes-')
        self.root = Path(self.temp)
        (self.root / ADDON).mkdir()
        (self.root / ADDON / 'ReleaseNotes.yaml').write_text(textwrap.dedent(text), encoding='utf-8')

    def run(self, *args: str) -> tuple[int, str]:
        buffer = io.StringIO()
        with contextlib.redirect_stdout(buffer), contextlib.redirect_stderr(buffer):
            code = ReleaseNotes.main(['--root', str(self.root)] + list(args))
        return code, buffer.getvalue()

    def check(self, target: str, version: str) -> tuple[int, str]:
        return self.run('check', '--addon', ADDON, '--target', target, '--version', version)

    def lua(self, target: str, version: str) -> tuple[int, str, str]:
        out = self.root / 'out' / 'ReleaseNotes.lua'
        code, log = self.run('lua', '--addon', ADDON, '--target', target, '--version', version, '--out', str(out))
        return code, log, out.read_text(encoding='utf-8') if out.exists() else ''

    def close(self):
        shutil.rmtree(self.temp, ignore_errors=True)


class ReleaseNotesTests(unittest.TestCase):
    def fixture(self, text: str) -> Fixture:
        fixture = Fixture(text)
        self.addCleanup(fixture.close)
        return fixture

    def errors(self, text: str) -> list[str]:
        document = ReleaseNotes.parse_document(textwrap.dedent(text))
        return ReleaseNotes.validate(document, ADDON, ReleaseNotes.known_targets())[1]

    def test_known_targets_come_from_release_profiles(self):
        self.assertEqual(set(ReleaseNotes.known_targets()), {'Retail', 'Mists', 'TBC', 'ClassicEra', 'Titan', 'Forever'})

    def test_valid_file_passes_for_each_built_target(self):
        fixture = self.fixture(VALID)
        for target, version in (('Mists', '1.10.0-api1'), ('Mists', '1.9.1-api1'), ('Forever', '0.8.2-api1')):
            code, log = fixture.check(target, version)
            self.assertEqual(code, 0, log)
            self.assertIn('OK', log)

    def test_missing_toc_version_fails(self):
        fixture = self.fixture(VALID)
        code, log = fixture.check('Mists', '1.10.1-api1')
        self.assertEqual(code, 1)
        self.assertIn('1.10.1-api1', log)
        code, log = fixture.check('Retail', '1.9.1-api1')
        self.assertEqual(code, 1)
        code, log, lua = fixture.lua('Mists', '1.10.1-api1')
        self.assertEqual(code, 1)
        self.assertEqual(lua, '')

    def test_missing_file_is_skipped(self):
        fixture = self.fixture(VALID)
        (fixture.root / ADDON / 'ReleaseNotes.yaml').unlink()
        code, log = fixture.check('Mists', '1.9.1-api1')
        self.assertEqual((code, log.startswith('SKIP')), (0, True))
        code, log, lua = fixture.lua('Mists', '1.9.1-api1')
        self.assertEqual((code, lua), (0, ''))
        self.assertIn('no ReleaseNotes.lua generated', log)

    def test_forever_never_gets_mists_only_items_or_versions(self):
        fixture = self.fixture(VALID)
        code, log, lua = fixture.lua('Forever', '0.8.2-api1')
        self.assertEqual(code, 0, log)
        self.assertNotIn('1.9.', lua)
        self.assertNotIn('1.10.0', lua)
        self.assertNotIn('Mists', lua)
        self.assertNotIn('version = "0.8.2-api1"', lua)  # Only a Mists-scoped item: nothing to show.
        self.assertIn('current = "0.8.2-api1"', lua)
        self.assertIn('version = "0.8.1-api1"', lua)
        code, log, mists = fixture.lua('Mists', '1.10.0-api1')
        self.assertIn('version = "1.9.2-api1"', mists)
        self.assertIn('只在熊猫人之谜', mists)

    def test_runtime_lua_shape_and_order(self):
        fixture = self.fixture(VALID)
        code, log, lua = fixture.lua('Mists', '1.10.0-api1')
        self.assertEqual(code, 0, log)
        self.assertTrue(lua.startswith('-- Generated from ReleaseNotes.yaml by the Yibo release packager. Do not edit.\n'
                                       'YiboReleaseNotes = YiboReleaseNotes or {}\n'
                                       'YiboReleaseNotes["YiboFixture"] = {\n'
                                       '    format = 1,\n    target = "Mists",\n    current = "1.10.0-api1",\n'))
        self.assertLess(lua.index('1.9.2-api1'), lua.index('1.9.1-api1'))
        self.assertIn('date = "2026-12-20"', lua)
        self.assertIn('notice = { zh = "需要 YiboCore 1.28.0 或更高版本。", en = "Requires YiboCore 1.28.0 or later." },', lua)
        self.assertNotIn('improved', lua)  # Empty category omitted.
        self.assertNotIn('targets', lua)
        self.assert_lua_compiles(lua)

    def test_empty_release_skipped_in_lua_but_valid_for_check(self):
        fixture = self.fixture(VALID)
        code, log = fixture.check('Mists', '1.10.0-api1')
        self.assertEqual(code, 0, log)
        code, log, lua = fixture.lua('Mists', '1.10.0-api1')
        self.assertIn('current = "1.10.0-api1"', lua)
        self.assertNotIn('version = "1.10.0-api1"', lua)

    def test_versions_above_current_are_excluded(self):
        fixture = self.fixture(VALID)
        code, log, lua = fixture.lua('Mists', '1.9.1-api1')
        self.assertEqual(code, 0, log)
        self.assertNotIn('1.9.2', lua)

    def test_runtime_caps_at_five_releases(self):
        versions = [f'1.{minor}.0' for minor in range(9, 0, -1)]
        text = 'format: 1\naddon: YiboFixture\nreleases:\n' + ''.join(release(v) for v in versions)
        fixture = self.fixture(text)
        code, log, lua = fixture.lua('Mists', '1.9.0')
        self.assertEqual(code, 0, log)
        shown = [v for v in versions if f'version = "{v}"' in lua]
        self.assertEqual(shown, versions[:5])

    def test_cap_counts_only_displayable_releases(self):
        text = 'format: 1\naddon: YiboFixture\nreleases:\n' + release('1.7.0', item=False) + ''.join(
            release(f'1.{minor}.0') for minor in range(6, 0, -1))
        fixture = self.fixture(text)
        code, log, lua = fixture.lua('Mists', '1.7.0')
        self.assertEqual(lua.count('version = '), 5)
        self.assertIn('"1.2.0"', lua)
        self.assertNotIn('"1.1.0"', lua)

    def test_version_compare_strips_suffix(self):
        key = ReleaseNotes.version_key
        self.assertEqual(key('1.9.1-api1'), key('1.9.1-api2'))
        self.assertEqual(key('1.9'), key('1.9.0-api1'))
        self.assertGreater(key('1.10.0-api1'), key('1.9.9-api1'))
        self.assertGreater(key('2.0.0'), key('1.99.99-api3'))

    def test_order_and_duplicates_per_target(self):
        base = 'format: 1\naddon: YiboFixture\nreleases:\n'
        errors = self.errors(base + release('1.9.0-api1') + release('1.10.0-api1'))
        self.assertTrue(any('newest first' in e for e in errors), errors)
        errors = self.errors(base + release('1.9.0-api1') + release('1.9.0-api1'))
        self.assertTrue(any('duplicates' in e for e in errors), errors)
        errors = self.errors(base + release('1.9.0-api1') + release('1.9.0-api2'))
        self.assertTrue(any('newest first' in e for e in errors), errors)

    def test_structure_rules(self):
        base = 'format: 1\naddon: YiboFixture\nreleases:\n'
        cases = {
            'format: 2\naddon: YiboFixture\nreleases:\n' + release('1.0.0'): 'format',
            'format: 1\naddon: YiboOther\nreleases:\n' + release('1.0.0'): 'addon',
            base + release('1.0.0', date='2026-13-01'): 'date',
            base + release('1.0.0', date='20261201'): 'date',
            base + '  - date: 2026-12-01\n    versions:\n      Classic: 1.0.0\n': 'unknown target',
            base + '  - date: 2026-12-01\n    versions:\n      Mists: 1.0.0\n    added:\n      - zh: 只有中文。\n': 'missing en',
            base + '  - date: 2026-12-01\n    versions:\n      Mists: 1.0.0\n    added:\n      - zh: ""\n        en: Text.\n': 'non-empty',
            base + '  - date: 2026-12-01\n    versions:\n      Mists: 1.0.0\n    fixed:\n'
                   '      - zh: 修复一个问题。\n        en: Fixed a problem.\n        targets: [Forever]\n': 'no version in this release',
        }
        for text, expected in cases.items():
            with self.subTest(expected=expected):
                errors = self.errors(text)
                self.assertTrue(any(expected in e for e in errors), errors)

    def test_length_and_count_limits(self):
        head = 'format: 1\naddon: YiboFixture\nreleases:\n  - date: 2026-12-01\n    versions:\n      Mists: 1.0.0\n'
        ok = '      - zh: ' + '字' * 40 + '\n        en: ' + 'a' * 100 + '\n'
        self.assertEqual(self.errors(head + '    added:\n' + ok), [])
        errors = self.errors(head + '    added:\n      - zh: ' + '字' * 41 + '\n        en: ' + 'a' * 101 + '\n')
        self.assertEqual(sum('limit' in e for e in errors), 2, errors)
        notice = '    notice:\n      zh: ' + '字' * 60 + '\n      en: ' + 'a' * 150 + '\n'
        self.assertEqual(self.errors(head + notice), [])
        errors = self.errors(head + notice.replace('字' * 60, '字' * 61))
        self.assertTrue(any('limit 60' in e for e in errors), errors)
        errors = self.errors(head + '    fixed:\n' + ok * 6)
        self.assertTrue(any('6 entries, limit 5' in e for e in errors), errors)

    def test_lint_rejects_technical_content(self):
        head = 'format: 1\naddon: YiboFixture\nreleases:\n  - date: 2026-12-01\n    versions:\n      Mists: 1.0.0\n    added:\n'
        cases = {
            '需要 API16 才能使用。': 'API version',
            '需要 api 16 才能使用。': 'API version',
            '接入 `action.opportunities` 提醒。': 'backtick',
            '支持 business-providers:1 提供者。': 'capability name',
            '新增提醒（实机待验）。': 'acceptance/testing status',
            '提醒功能已通过验收。': 'acceptance/testing status',
            '提醒功能离线通过。': 'acceptance/testing status',
        }
        for text, label in cases.items():
            with self.subTest(text=text):
                errors = self.errors(head + f'      - zh: "{text}"\n        en: Plain text.\n')
                self.assertTrue(any(label in e for e in errors), errors)
        self.assertEqual(self.errors(head + '      - zh: 需要 YiboCore 1.28.0 或更高版本。\n        en: "Opens at 10:30 daily."\n'), [])

    def test_lua_escaping(self):
        self.assertEqual(ReleaseNotes.lua_string('a"b\\c\nd'), '"a\\"b\\\\c\\nd"')
        self.assertEqual(ReleaseNotes.lua_string('中「文」'), '"中「文」"')
        self.assertEqual(ReleaseNotes.lua_string('x\x01y\rz'), '"x\\001y\\rz"')
        view = {'version': '1.0.0', 'date': '2026-12-01',
                'added': [{'zh': '引号"和\\反斜杠', 'en': 'Line1\nLine2 "quoted" \\ end', 'zhTW': '繁體'}]}
        lua = ReleaseNotes.render_lua(ADDON, 'Mists', '1.0.0', [view])
        self.assertIn('{ zh = "引号\\"和\\\\反斜杠", en = "Line1\\nLine2 \\"quoted\\" \\\\ end", zhTW = "繁體" },', lua)
        self.assert_lua_compiles(lua)

    def test_markdown_ranges_and_empty_release(self):
        fixture = self.fixture(VALID)
        out = fixture.root / 'notes.md'
        code, log = fixture.run('markdown', '--addon', ADDON, '--target', 'Mists', '--from', '1.9.1-api1',
                                '--to', '1.10.0-api1', '--lang', 'zh', '--out', str(out))
        self.assertEqual(code, 0, log)
        text = out.read_text(encoding='utf-8')
        self.assertIn('## 1.10.0-api1 (2026-12-22)\n\n本次更新包含内部改进，无功能变化。', text)
        self.assertIn('### 修复\n\n- 修复只在熊猫人之谜出现的问题。', text)
        self.assertNotIn('1.9.1-api1', text)
        code, log = fixture.run('markdown', '--addon', ADDON, '--target', 'Forever', '--from', 'none',
                                '--to', '0.8.2-api1', '--lang', 'en', '--out', str(out))
        text = out.read_text(encoding='utf-8')
        self.assertIn('## 0.8.2-api1 (2026-12-21)\n\nInternal improvements; no gameplay-facing changes.', text)
        self.assertIn('> **Important:** Requires YiboCore 1.28.0 or later.', text)
        self.assertIn('### New\n\n- The Action Hub now reminds you about "expiring" mail.', text)
        self.assertNotIn('Mists', text)
        code, log = fixture.run('markdown', '--addon', ADDON, '--target', 'Forever', '--from', 'none',
                                '--to', '0.8.9-api1', '--lang', 'en')
        self.assertEqual(code, 1)

    def assert_lua_compiles(self, lua: str):
        compiler = shutil.which('luac')
        if not compiler:
            return
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'ReleaseNotes.lua'
            path.write_text(lua, encoding='utf-8', newline='\n')
            result = subprocess.run([compiler, '-p', str(path)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == '__main__':
    unittest.main()
