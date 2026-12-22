"""Validate and render player release notes (<Addon>/ReleaseNotes.yaml, format v1).

Spec: Docs/玩家更新说明规范.md. Requires PyYAML (pip install pyyaml); otherwise stdlib only.

  check     validate the file for one target build; the TOC version must have a record
  lua       write the runtime ReleaseNotes.lua injected by Tools/Build-ReleasePackages.ps1
  markdown  channel release notes (CurseForge / Wago / GitHub) for a version range

An addon without ReleaseNotes.yaml is skipped: check and lua exit 0 and lua writes nothing.
Exit codes: 0 ok / skipped, 1 validation failed, 2 usage error, 3 PyYAML unavailable.
"""
from __future__ import annotations

import argparse
import datetime
from pathlib import Path
import re
import sys

try:
    import yaml
except ImportError:  # Reported only when a ReleaseNotes.yaml actually has to be read.
    yaml = None

ROOT = Path(__file__).resolve().parents[1]
PROFILES = Path(__file__).resolve().with_name('ReleaseProfiles.psd1')
SOURCE_NAME = 'ReleaseNotes.yaml'
FORMAT = 1
CATEGORIES = ('added', 'improved', 'fixed')
REQUIRED_LANGS = ('zh', 'en')
OPTIONAL_LANGS = ('zhTW',)
TEXT_LIMITS = {
    'item': {'zh': 40, 'zhTW': 40, 'en': 100},
    'notice': {'zh': 60, 'zhTW': 60, 'en': 150},
}
MAX_ITEMS = 5
MAX_RUNTIME_RELEASES = 5
RELEASE_KEYS = {'date', 'versions', 'notice'} | set(CATEGORIES)
ENTRY_KEYS = set(REQUIRED_LANGS) | set(OPTIONAL_LANGS) | {'targets'}
VERSION = re.compile(r'^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)*$')
VERSION_NUMBERS = re.compile(r'^(\d+(?:\.\d+)*)')
DATE = re.compile(r'^\d{4}-\d{2}-\d{2}$')
ADDON = re.compile(r'^Yibo[A-Za-z0-9]+$')
PROFILE_TARGET = re.compile(r'^\s*([A-Za-z]+)\s*=\s*@\{\s*Slug\s*=', re.M)
# Spec §2.2: technical content that must never reach players.
LINT = (
    (re.compile('`'), 'backtick'),
    (re.compile(r'API\s*\d+', re.I), 'API version'),
    (re.compile(r'[a-z][a-z.-]*:\d+'), 'capability name'),
    (re.compile('待验|验收|实机|离线通过'), 'acceptance/testing status'),
)
EMPTY_RELEASE = {
    'zh': '本次更新包含内部改进，无功能变化。',
    'en': 'Internal improvements; no gameplay-facing changes.',
}
MARKDOWN_LABELS = {
    'zh': {'notice': '重要提示：', 'added': '新增', 'improved': '优化', 'fixed': '修复'},
    'en': {'notice': 'Important:', 'added': 'New', 'improved': 'Improved', 'fixed': 'Fixed'},
}


class UsageError(Exception):
    pass


def known_targets() -> list[str]:
    """Product target keys from the top-level Targets table of ReleaseProfiles.psd1."""
    targets = PROFILE_TARGET.findall(PROFILES.read_text(encoding='utf-8-sig'))
    if not targets:
        raise UsageError(f'No product targets found in {PROFILES}')
    return targets


def version_key(version: str) -> tuple[int, ...]:
    """Spec §3.4: drop the suffix (-api1 ...), compare major.minor.patch numerically, missing parts are 0."""
    match = VERSION_NUMBERS.match(version)
    if not match:
        raise ValueError(f'Not a release version: {version}')
    parts = [int(part) for part in match.group(1).split('.')]
    while len(parts) < 3:
        parts.append(0)
    while len(parts) > 3 and parts[-1] == 0:
        parts.pop()
    return tuple(parts)


if yaml is not None:
    class _StrictLoader(yaml.SafeLoader):
        """SafeLoader that rejects duplicate mapping keys instead of silently keeping the last one."""

    def _construct_mapping(loader, node, deep=False):
        seen = set()
        for key_node, _ in node.value:
            key = loader.construct_object(key_node, deep=deep)
            if key in seen:
                raise yaml.constructor.ConstructorError(
                    None, None, f'duplicate key {key!r}', key_node.start_mark)
            seen.add(key)
        return yaml.SafeLoader.construct_mapping(loader, node, deep=deep)

    _StrictLoader.add_constructor(yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, _construct_mapping)
    # Keep dates as text so invalid ones (2026-13-01) are reported by validate() instead of raising.
    _StrictLoader.add_constructor('tag:yaml.org,2002:timestamp', yaml.SafeLoader.construct_yaml_str)


def parse_document(text: str):
    if yaml is None:
        raise ImportError('PyYAML is required to read ReleaseNotes.yaml (pip install pyyaml).')
    return yaml.load(text, Loader=_StrictLoader)


def load_document(path: Path):
    return parse_document(path.read_text(encoding='utf-8-sig'))


def _entry(value, where: str, kind: str, versions: dict, targets: list[str], errors: list[str]):
    if not isinstance(value, dict):
        errors.append(f'{where}: must be a mapping with zh and en')
        return None
    for key in value:
        if key not in ENTRY_KEYS:
            errors.append(f'{where}: unknown field {key!r}')
    entry = {}
    for lang in REQUIRED_LANGS + OPTIONAL_LANGS:
        if lang not in value:
            if lang in REQUIRED_LANGS:
                errors.append(f'{where}: missing {lang}')
            continue
        text = value[lang]
        if not isinstance(text, str) or not text.strip():
            errors.append(f'{where}.{lang}: must be non-empty text')
            continue
        text = text.strip()
        limit = TEXT_LIMITS[kind][lang]
        if len(text) > limit:
            errors.append(f'{where}.{lang}: {len(text)} characters, limit {limit}: {text}')
        for pattern, label in LINT:
            found = pattern.search(text)
            if found:
                errors.append(f'{where}.{lang}: technical content ({label} "{found.group(0)}") is not player-facing: {text}')
        entry[lang] = text
    if 'targets' in value:
        scope = value['targets']
        if not isinstance(scope, list) or not scope or not all(isinstance(t, str) for t in scope):
            errors.append(f'{where}.targets: must be a non-empty list of target names')
        else:
            for target in scope:
                if target not in targets:
                    errors.append(f'{where}.targets: unknown target {target!r}')
                elif target not in versions:
                    errors.append(f'{where}.targets: {target} has no version in this release')
            if len(set(scope)) != len(scope):
                errors.append(f'{where}.targets: duplicate target')
            entry['targets'] = list(scope)
    return entry


def validate(document, addon: str, targets: list[str]) -> tuple[list[dict], list[str]]:
    """Validate a parsed document against spec §3.2 / §4.2; returns normalized releases and errors."""
    errors: list[str] = []
    if not isinstance(document, dict):
        return [], ['file: top level must be a mapping with format, addon and releases']
    for key in document:
        if key not in ('format', 'addon', 'releases'):
            errors.append(f'file: unknown field {key!r}')
    if document.get('format') != FORMAT or isinstance(document.get('format'), bool):
        errors.append(f'format: must be {FORMAT}, found {document.get("format")!r}')
    if document.get('addon') != addon:
        errors.append(f'addon: must equal the addon directory name {addon!r}, found {document.get("addon")!r}')
    raw_releases = document.get('releases')
    if not isinstance(raw_releases, list) or not raw_releases:
        errors.append('releases: must be a non-empty list')
        return [], errors
    releases = []
    for index, raw in enumerate(raw_releases):
        where = f'releases[{index}]'
        if not isinstance(raw, dict):
            errors.append(f'{where}: must be a mapping')
            continue
        for key in raw:
            if key not in RELEASE_KEYS:
                errors.append(f'{where}: unknown field {key!r}')
        release = {'index': index}
        date = raw.get('date')
        if isinstance(date, datetime.date) and not isinstance(date, datetime.datetime):
            date = date.isoformat()  # Documents parsed by another loader.
        if isinstance(date, str) and DATE.match(date):
            try:
                release['date'] = datetime.date.fromisoformat(date).isoformat()
            except ValueError:
                errors.append(f'{where}.date: not a calendar date: {date}')
        else:
            errors.append(f'{where}.date: must be YYYY-MM-DD, found {date!r}')
        versions = raw.get('versions')
        release['versions'] = {}
        if not isinstance(versions, dict) or not versions:
            errors.append(f'{where}.versions: must map at least one target to its TOC version')
            versions = {}
        for target, version in versions.items():
            if target not in targets:
                errors.append(f'{where}.versions: unknown target {target!r} (known: {", ".join(targets)})')
            elif not isinstance(version, str) or not VERSION.match(version):
                errors.append(f'{where}.versions.{target}: must be a full TOC version string such as "1.9.1-api1", found {version!r}')
            else:
                release['versions'][target] = version
        if raw.get('notice') is not None:
            if isinstance(raw['notice'], list):
                errors.append(f'{where}.notice: at most one notice per release (a mapping, not a list)')
            else:
                release['notice'] = _entry(raw['notice'], f'{where}.notice', 'notice', release['versions'], targets, errors)
        for category in CATEGORIES:
            items = raw.get(category)
            if items is None:
                release[category] = []
                continue
            if not isinstance(items, list):
                errors.append(f'{where}.{category}: must be a list')
                release[category] = []
                continue
            if len(items) > MAX_ITEMS:
                errors.append(f'{where}.{category}: {len(items)} entries, limit {MAX_ITEMS}')
            release[category] = [entry for entry in (
                _entry(item, f'{where}.{category}[{position}]', 'item', release['versions'], targets, errors)
                for position, item in enumerate(items)) if entry is not None]
        releases.append(release)
    # Spec §3.4 / §4.2: per target, versions are unique and strictly newest-first.
    for target in targets:
        previous = None
        seen: dict[str, int] = {}
        for release in releases:
            version = release['versions'].get(target)
            if version is None:
                continue
            if version in seen:
                errors.append(f'releases[{release["index"]}].versions.{target}: {version} duplicates releases[{seen[version]}]')
            else:
                seen[version] = release['index']
                if previous is not None and version_key(version) >= version_key(previous[1]):
                    errors.append(f'releases[{release["index"]}].versions.{target}: {version} is not older than '
                                  f'{previous[1]} in releases[{previous[0]}]; list newest first')
            previous = (release['index'], version)
    return releases, errors


def check_build(releases: list[dict], target: str, version: str) -> list[str]:
    if not any(release['versions'].get(target) == version for release in releases):
        return [f'versions: no release records {target} {version} (the TOC version being built); '
                f'add a release entry, using only date and versions if players see no change']
    return []


def for_target(release: dict, target: str) -> dict:
    """Release content visible on one target, after per-entry targets filtering."""
    def visible(entry):
        return entry is not None and ('targets' not in entry or target in entry['targets'])
    view = {'version': release['versions'][target], 'date': release['date']}
    if visible(release.get('notice')):
        view['notice'] = release['notice']
    for category in CATEGORIES:
        items = [item for item in release[category] if visible(item)]
        if items:
            view[category] = items
    return view


def has_content(view: dict) -> bool:
    return 'notice' in view or any(category in view for category in CATEGORIES)


def target_releases(releases: list[dict], target: str) -> list[dict]:
    views = [for_target(release, target) for release in releases if target in release['versions']]
    return sorted(views, key=lambda view: version_key(view['version']), reverse=True)


def runtime_releases(releases: list[dict], target: str, current: str) -> list[dict]:
    limit = version_key(current)
    shown = [view for view in target_releases(releases, target)
             if version_key(view['version']) <= limit and has_content(view)]
    return shown[:MAX_RUNTIME_RELEASES]


def lua_string(text: str) -> str:
    out = []
    for char in text:
        if char == '\\':
            out.append('\\\\')
        elif char == '"':
            out.append('\\"')
        elif char == '\n':
            out.append('\\n')
        elif char == '\r':
            out.append('\\r')
        elif char == '\t':
            out.append('\\t')
        elif ord(char) < 32 or ord(char) == 127:
            out.append('\\%03d' % ord(char))
        else:
            out.append(char)  # UTF-8 is written as raw bytes, which Lua 5.1 strings carry unchanged.
    return '"' + ''.join(out) + '"'


def lua_text(entry: dict) -> str:
    fields = [f'{lang} = {lua_string(entry[lang])}' for lang in REQUIRED_LANGS + OPTIONAL_LANGS if lang in entry]
    return '{ ' + ', '.join(fields) + ' }'


def render_lua(addon: str, target: str, current: str, views: list[dict]) -> str:
    lines = [
        '-- Generated from ReleaseNotes.yaml by the Yibo release packager. Do not edit.',
        'YiboReleaseNotes = YiboReleaseNotes or {}',
        f'YiboReleaseNotes[{lua_string(addon)}] = {{',
        f'    format = {FORMAT},',
        f'    target = {lua_string(target)},',
        f'    current = {lua_string(current)},',
        '    releases = {',
    ]
    for view in views:
        lines += [
            '        {',
            f'            version = {lua_string(view["version"])},',
            f'            date = {lua_string(view["date"])},',
        ]
        if 'notice' in view:
            lines.append(f'            notice = {lua_text(view["notice"])},')
        for category in CATEGORIES:
            if category in view:
                lines.append(f'            {category} = {{')
                lines += [f'                {lua_text(item)},' for item in view[category]]
                lines.append('            },')
        lines.append('        },')
    lines += ['    },', '}']
    return '\n'.join(lines) + '\n'


def render_markdown(target: str, views: list[dict], lang: str) -> str:
    labels = MARKDOWN_LABELS[lang]
    lines = []
    for view in views:
        lines += [f'## {view["version"]} ({view["date"]})', '']
        if not has_content(view):
            lines += [EMPTY_RELEASE[lang], '']
            continue
        if 'notice' in view:
            lines += [f'> **{labels["notice"]}** {view["notice"][lang]}', '']
        for category in CATEGORIES:
            if category in view:
                lines += [f'### {labels[category]}', '']
                lines += [f'- {item[lang]}' for item in view[category]]
                lines.append('')
    return '\n'.join(lines).rstrip('\n') + '\n'


def _load_valid(root: Path, addon: str, target: str):
    """Returns (path, releases) or (path, None) when the addon has no ReleaseNotes.yaml."""
    targets = known_targets()
    if not ADDON.match(addon) or not (root / addon).is_dir():
        raise UsageError(f'Unknown addon directory: {addon}')
    if target not in targets:
        raise UsageError(f'Unknown target {target!r} (known: {", ".join(targets)})')
    path = root / addon / SOURCE_NAME
    if not path.is_file():
        return path, None
    if yaml is None:
        raise ImportError('PyYAML is required to read ReleaseNotes.yaml (pip install pyyaml).')
    try:
        document = load_document(path)
    except yaml.YAMLError as error:
        return path, ['YAML: ' + str(error).replace('\n', ' ')]
    return path, validate(document, addon, targets)


def _fail(path: Path, errors: list[str]) -> int:
    print(f'ERROR: {path} failed release notes validation ({len(errors)} problem(s)):')
    for error in errors:
        print(f'  - {error}')
    return 1


def _require_version(value: str, label: str) -> str:
    if not VERSION.match(value):
        raise UsageError(f'{label} is not a release version: {value}')
    return value


def main(argv: list[str] | None = None) -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(errors='backslashreplace')
        except AttributeError:
            pass
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--root', type=Path, default=ROOT, help='Workspace root (default: repository root)')
    commands = parser.add_subparsers(dest='command', required=True)
    for name in ('check', 'lua'):
        command = commands.add_parser(name)
        command.add_argument('--addon', required=True)
        command.add_argument('--target', required=True)
        command.add_argument('--version', required=True, help='TOC ## Version of the target being built')
        if name == 'lua':
            command.add_argument('--out', required=True, type=Path)
    command = commands.add_parser('markdown')
    command.add_argument('--addon', required=True)
    command.add_argument('--target', required=True)
    command.add_argument('--from', dest='start', required=True, help='Exclusive lower version, or "none"')
    command.add_argument('--to', dest='end', required=True, help='Inclusive upper version')
    command.add_argument('--lang', required=True, choices=('zh', 'en'))
    command.add_argument('--out', type=Path, help='Write UTF-8 Markdown here instead of stdout')
    args = parser.parse_args(argv)
    try:
        if args.command == 'markdown':
            end = _require_version(args.end, '--to')
            start = None if args.start.lower() == 'none' else _require_version(args.start, '--from')
        else:
            _require_version(args.version, '--version')
        path, result = _load_valid(args.root.resolve(), args.addon, args.target)
    except UsageError as error:
        print(f'ERROR: {error}', file=sys.stderr)
        return 2
    except ImportError as error:
        print(f'ERROR: {error}')
        return 3
    if result is None:
        if args.command == 'markdown':
            print(f'ERROR: {args.addon} has no {SOURCE_NAME}.')
            return 1
        if args.command == 'lua':
            print(f'SKIP: {args.addon} has no {SOURCE_NAME}; no ReleaseNotes.lua generated.')
        else:
            print(f'SKIP: {args.addon} has no {SOURCE_NAME}; release notes check not applicable.')
        return 0
    if isinstance(result, list):
        return _fail(path, result)
    releases, errors = result
    if args.command in ('check', 'lua'):
        errors = errors + check_build(releases, args.target, args.version)
    if errors:
        return _fail(path, errors)
    if args.command == 'check':
        print(f'OK: {args.addon} {args.target} {args.version} release notes valid ({len(releases)} release record(s)).')
        return 0
    if args.command == 'lua':
        views = runtime_releases(releases, args.target, args.version)
        args.out.parent.mkdir(parents=True, exist_ok=True)
        with args.out.open('w', encoding='utf-8', newline='\n') as handle:
            handle.write(render_lua(args.addon, args.target, args.version, views))
        print(f'OK: wrote {args.out} with {len(views)} release(s) for {args.addon} {args.target} {args.version}.')
        return 0
    lower = version_key(start) if start else None
    upper = version_key(end)
    views = [view for view in target_releases(releases, args.target)
             if version_key(view['version']) <= upper and (lower is None or version_key(view['version']) > lower)]
    if not any(view['version'] == end for view in views):
        print(f'ERROR: {args.target} {end} has no release record in {path}.')
        return 1
    text = render_markdown(args.target, views, args.lang)
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        with args.out.open('w', encoding='utf-8', newline='\n') as handle:
            handle.write(text)
    else:
        sys.stdout.buffer.write(text.encode('utf-8'))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
