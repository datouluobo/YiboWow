"""Generate source-client notes with the release packager's validation and renderer."""
import json
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'Tools'))
import ReleaseNotes as notes

PROJECTS = {'Forever': 'WOW_PROJECT_CAMELOT', 'Mists': 'WOW_PROJECT_MISTS_CLASSIC'}


def render(profiles, target, project):
    # Shadow the package global so only loaded addons reach Core at login.
    chunks = [f'''local _, ns = ...
if type({project}) ~= "number" or WOW_PROJECT_ID ~= {project} then return end
local YiboReleaseNotes = {{}}
''']
    versions = {}
    for addon, profile in sorted(profiles.items()):
        spec = profile['Targets'].get(target)
        if not spec:
            continue
        toc = ROOT / addon / spec['SourceToc']
        matches = re.findall(r'^##[ \t]*Version:[ \t]*(\S+)\s*$', toc.read_text('utf-8-sig'), re.M)
        if len(matches) != 1:
            raise ValueError(f'{toc}: expected exactly one Version')
        version = matches[0]
        source = toc.parent / notes.SOURCE_NAME
        releases, errors = notes.validate(notes.load_document(source), addon, notes.known_targets())
        if not errors:
            errors = notes.check_build(releases, target, version)
        if errors:
            raise ValueError(f'{source} ({target} {version}): {errors}')
        views = notes.runtime_releases(releases, target, version)
        chunks.append(notes.render_lua(addon, target, version, views))
        versions[addon] = version
    if 'YiboCore' not in versions:
        raise ValueError(f'{target}: missing Core profile')
    chunks.append('ns.notes = YiboReleaseNotes\n')
    print(f'{target}: {len(versions)} addons, Core {versions["YiboCore"]}')
    return '\n'.join(chunks).encode('utf-8')


def main():
    profiles = json.loads(subprocess.check_output([
        'pwsh', '-NoProfile', '-Command',
        "(Import-PowerShellDataFile Tools/ReleaseProfiles.psd1).Addons | ConvertTo-Json -Depth 16 -Compress",
    ], cwd=ROOT))
    outputs = {name + '.lua': render(profiles, name, project) for name, project in PROJECTS.items()}
    folder = HERE / 'Generated'
    folder.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=folder) as temp:
        for name, data in outputs.items():
            (Path(temp) / name).write_bytes(data)
        for name, data in outputs.items():
            dest = folder / name
            if not dest.exists() or dest.read_bytes() != data:
                (Path(temp) / name).replace(dest)
                print(f'Updated {name}')


if __name__ == '__main__':
    main()
