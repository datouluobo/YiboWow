"""From repo root: python -B _NonRelease/CoreForever/CompareBusinessPages.py (lupa.lua51)."""
import difflib
import io
from pathlib import Path
import subprocess
import tarfile

from lupa.lua51 import LuaRuntime


BASE = '5d7aa75'
SPEC = Path(__file__).with_name('BusinessPages.lua')


def replay(files=None):
    lua = LuaRuntime(unpack_returned_tuples=True)
    if files is not None:
        # Feed the baseline manifests and Lua sources to the same test fixture in memory.
        lua.globals().source = files.__getitem__
        lua.execute(r'''
            local load, lines = loadfile, io.lines
            function loadfile(path)
                if path:match('^Yibo') then return loadstring(source(path), '@' .. path) end
                return load(path)
            end
            function io.lines(path)
                if path:match('^Yibo') then return source(path):gmatch('[^\r\n]+') end
                return lines(path)
            end
        ''')
    return lua.execute(SPEC.read_bytes(), files is None).splitlines()


def main():
    data = subprocess.check_output(['git', 'archive', BASE, '--', *[
        f':(glob){addon}/**/*.{ext}' for addon in ('YiboCore', 'YiboCurrency', 'YiboReputation')
        for ext in ('lua', 'toc')]])
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        files = {item.name: archive.extractfile(item).read() for item in archive if item.isfile()}
    before, after = replay(files), replay()
    if before != after:
        raise SystemExit('\n'.join(difflib.unified_diff(before, after, BASE, 'workspace', lineterm='')))
    for line in after:
        if line.startswith('page '):
            print(line)
    print(f'PASS: {len(after)} records match {BASE}; Forever theme checks passed')


if __name__ == '__main__':
    main()
