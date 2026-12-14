"""Fixture workspace for the shipped-file localization audit.

Run from the workspace root:  python _NonRelease/Localization/CheckerSpec.py
Builds a throwaway workspace with real files (TOC, Lua) in a temporary
directory and points Tools/Check-Localization.py at it, so the audit runs its
real TOC/glob/toc_lua paths instead of hand-written path doubles.
Covers owner resources (missing English, format mismatch, unknown keys,
comment masking, hardcoded and reference counts) and the rule exemption for
<Addon>/Common/TocHint.lua. Negative mutations of the hint template are in
_NonRelease/TocHintCheck/RuleSpec.py.
"""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('localization_checker', Path(__file__).resolve().parents[2] / 'Tools/Check-Localization.py')
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

HINT = '''-- Missing-target hint.
local messages = {
    zh = "|cff20e070[Yibo]|r 示例：未选中可用的目标 TOC。",
    en = "|cff20e070[Yibo]|r Example: No supported target TOC was selected.",
}
local locale = GetLocale and GetLocale() or "enUS"
local language = (locale == "zhCN" or locale == "zhTW") and "zh" or "en"
if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(messages[language]) end
'''

FILES = {
    'YiboCore/YiboCore_Forever.toc': '## Interface: 16001\nLocales/zhCN.lua\nLocales/enUS.lua\nRuntime/Example.lua\n',
    'YiboCore/Locales/zhCN.lua': '["CORE.ONE"] = "数量：%d",',
    'YiboCore/Locales/enUS.lua': '["CORE.ONE"] = "Count: %d",',
    'YiboCore/Locales/SettingsLocale.lua': '',
    'YiboCore/Runtime/Example.lua': '-- "注释不统计"\nCore:Text("CORE.ONE", 3)\n',
    # Default TOC loads only the hint; the target TOC loads the business files.
    'YiboExample/YiboExample.toc': '## Interface: 16001\n## X-Yibo-Target: Hint\n\nCommon/TocHint.lua\n',
    'YiboExample/YiboExample_Forever.toc': '## Interface: 16001\nLocales.lua\nPage.lua\n',
    'YiboExample/Common/TocHint.lua': HINT,
    'YiboExample/Locales.lua': '''
Core.Locale:Register("YiboExample", "zh", { ["OK"] = "数量：%d", ["MISSING"] = "缺英文" })
Core.Locale:Register("YiboExample", "en", { ["OK"] = "Count: %s }" })
''',
    'YiboExample/Page.lua': '''
-- Core.Locale:Get("YiboExample", "COMMENT")
Core.Locale:Get("YiboExample", "OK", 3)
Core.Locale:Get("YiboExample", "UNKNOWN")
local text = "硬编码"
''',
    # Same shape, but the hint gained business logic: no exemption.
    'YiboBroken/YiboBroken.toc': '## Interface: 16001\n## X-Yibo-Target: Hint\n\nCommon/TocHint.lua\n',
    'YiboBroken/YiboBroken_Forever.toc': '## Interface: 16001\nMain.lua\n',
    'YiboBroken/Main.lua': 'local ok = true\n',
    'YiboBroken/Common/TocHint.lua': HINT + 'YiboBrokenDB = {}\n',
}


class CheckerSpec(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        root = Path(cls.tmp.name)
        for relative, content in FILES.items():
            path = root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding='utf-8')
        with patch.object(checker, 'ROOT', root):
            cls.result = checker.audit(['YiboCore', 'YiboExample', 'YiboBroken'])

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_owner_resources_missing_keys_formats_and_comments(self):
        result = self.result
        self.assertEqual(result['missingEnglish'], ['YiboExample:MISSING'])
        self.assertEqual(result['formatMismatch'], ['YiboExample:OK'])
        self.assertEqual([x['key'] for x in result['unknownKeys']], ['YiboExample:UNKNOWN'])
        self.assertEqual(result['addons']['YiboCore']['hardcodedCandidates'], 0)
        self.assertEqual(result['addons']['YiboCore']['localizedReferences'], 1)
        self.assertEqual(result['addons']['YiboExample']['hardcodedCandidates'], 1)
        self.assertEqual(result['addons']['YiboExample']['localizedReferences'], 2)

    def test_template_toc_hint_is_exempt_by_rule(self):
        result = self.result
        self.assertEqual([x['path'] for x in result['tocHints']], ['YiboExample/Common/TocHint.lua'])
        self.assertEqual(result['tocHints'][0]['note'], '')
        self.assertNotIn('YiboExample/Common/TocHint.lua', result['addons']['YiboExample']['regions'])
        self.assertFalse(any(x['path'].endswith('TocHint.lua') for x in result['exceptions']))

    def test_hint_with_extra_logic_is_audited_like_any_file(self):
        result = self.result
        self.assertEqual(result['tocHintRejected'], [{'path': 'YiboBroken/Common/TocHint.lua',
                                                      'reason': 'code differs from the missing-target hint template'}])
        self.assertEqual(result['addons']['YiboBroken']['regions'], {'YiboBroken/Common/TocHint.lua': 1})


if __name__ == '__main__': unittest.main()
