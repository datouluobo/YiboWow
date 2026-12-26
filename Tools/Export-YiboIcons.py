"""Export stable current assets from addon-owned bitmap masters; never touch archives.

Usage:
  python Tools/Export-YiboIcons.py                    # export every 'master' addon, rewrite Manifest/preview
  python Tools/Export-YiboIcons.py --only YiboMail     # export only the named addon(s), comma separated
  python Tools/Export-YiboIcons.py --manifest-only     # rewrite Manifest.json and NativeSizePreview.png only

Pipelines (REGISTRY):
  master    -- exported here: Lanczos from the 312px <Addon>Icon-master.png (2026-10-14 series rule).
  external  -- exported by the addon's own Docs/Design/<Addon>-Logo/export-final.cjs from a 1024 source
               (small sizes use the P2 pass, 512/1024 come from the 1024 source). The 312 master there is an
               output, not a source, so this tool never re-exports these addons; it only records them in the
               Manifest so Tools/Check-YiboIconAssets.py validates them like every other addon.
"""
from pathlib import Path
import argparse
import hashlib
import json
import re
import shutil
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / 'Docs/Design/Yibo系列Logo-20261014'
# revision = current visual revision (archives in Media/vN are earlier revisions).
REGISTRY = {
    'YiboCore': {'revision': 21}, 'YiboMail': {'revision': 2}, 'YiboVault': {'revision': 3},
    'YiboBuilds': {'revision': 2}, 'YiboAutoOpen': {'revision': 3}, 'YiboCurrency': {'revision': 2},
    'YiboCrafting': {'revision': 3}, 'YiboTodo': {'revision': 7}, 'YiboReputation': {'revision': 2},
    'YiboAltoBoss': {'revision': 1}, 'YiboLegendary': {'revision': 2}, 'YiboMounts': {'revision': 2},
    'YiboBeastPaths': {'revision': 1}, 'YiboQuestBlocker': {'revision': 1}, 'YiboTaskHub': {'revision': 2},
    # Registered 2026-12-10; assets come from their own design exporters.
    'YiboNPCInteract': {'revision': 3, 'pipeline': 'external', 'design': 'Docs/Design/YiboNPCInteract-Logo',
        'exporter': 'Docs/Design/YiboNPCInteract-Logo/export-final.cjs', 'designed': '2026-12-02'},
    'YiboLegacy': {'revision': 1, 'pipeline': 'external', 'design': 'Docs/Design/YiboLegacy-Logo',
        'exporter': 'Docs/Design/YiboLegacy-Logo/export-final.cjs', 'designed': '2026-12-03'},
    'YiboRoster': {'revision': 1, 'pipeline': 'external', 'design': 'Docs/Design/YiboRoster-Logo',
        'exporter': 'Docs/Design/YiboRoster-Logo/export-final.cjs', 'designed': '2026-12-10'},
    'YiboTransmog': {'revision': 1, 'pipeline': 'external', 'design': 'Docs/Design/YiboTransmog-Logo',
        'exporter': 'Docs/Design/YiboTransmog-Logo/export-final.cjs', 'designed': '2026-12-10'},
    'YiboUI': {'revision': 1, 'pipeline': 'external', 'design': 'Docs/Design/YiboUI-Logo',
        'exporter': 'Docs/Design/YiboUI-Logo/export-final.cjs', 'designed': '2026-12-26'},
}
SIZES = (16, 24, 32, 64, 128, 512, 1024)
TGA_SIZES = (16, 32, 64, 128, 512, 1024)


def stem(addon): return f'{addon}Icon'
def pipeline(addon): return REGISTRY[addon].get('pipeline', 'master')
def media(addon): return ROOT / addon / 'Media'


def export_master(addon):
    """Series rule: Lanczos from the 312px master, outermost pixel cleared."""
    master = Image.open(media(addon) / f'{stem(addon)}-master.png').convert('RGBA')
    assert master.size == (312, 312), addon
    target = media(addon); target.mkdir(parents=True, exist_ok=True)
    base = stem(addon)
    for size in SIZES:
        icon = master.resize((size, size), Image.Resampling.LANCZOS)
        alpha = icon.getchannel('A')
        ImageDraw.Draw(alpha).rectangle((0, 0, size - 1, size - 1), outline=0, width=1)
        icon.putalpha(alpha)
        icon.save(target / f'{base}-{size}.png')
        if size in TGA_SIZES: icon.save(target / f'{base}-{size}.tga', compression=None)
    shutil.copy2(target / f'{base}-128.png', target / f'{base}.png')
    shutil.copy2(target / f'{base}-64.tga', target / f'{base}.tga')
    shutil.copy2(target / f'{base}-1024.png', target / f'{addon}Logo.png')
    shutil.copy2(target / f'{base}-512.tga', target / f'{addon}Logo.tga')


def manifest_entry(addon):
    info = REGISTRY[addon]
    entry = {'directory': f'{addon}/Media', 'stem': stem(addon), 'source_visual_revision': info['revision'],
        'pipeline': pipeline(addon),
        'archives': sorted(p.name for p in media(addon).iterdir() if p.is_dir() and re.fullmatch(r'v\d+', p.name))}
    for key in ('design', 'exporter', 'designed'):
        if key in info: entry[key] = info[key]
    return entry


def build_preview():
    """Native-size preview from the files currently in each Media folder (what the client actually loads)."""
    preview = Image.new('RGB', (750, len(REGISTRY) * 82 + 50), '#777777')
    draw = ImageDraw.Draw(preview)
    font = ImageFont.truetype('C:/Windows/Fonts/arial.ttf', 15)
    draw.text((12, 12), 'Yibo icons: 24 / 32 / 64 px (native size, current Media files)', font=font, fill='white')
    for i, addon in enumerate(REGISTRY):
        draw.text((12, 58 + i * 82), f'{addon} ({pipeline(addon)})', font=font, fill='white')
        for size, x in ((24, 260), (32, 350), (64, 450)):
            icon = Image.open(media(addon) / f'{stem(addon)}-{size}.png').convert('RGBA')
            preview.paste(icon, (x, 50 + i * 82), icon)
    preview.save(DESIGN / 'NativeSizePreview.png')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--only', help='comma separated addon names to export')
    parser.add_argument('--manifest-only', action='store_true', help='rewrite Manifest.json and preview, export nothing')
    args = parser.parse_args()
    DESIGN.mkdir(parents=True, exist_ok=True)

    exported, skipped = [], []
    if not args.manifest_only:
        names = [n.strip() for n in args.only.split(',')] if args.only else list(REGISTRY)
        unknown = [n for n in names if n not in REGISTRY]
        if unknown: raise SystemExit(f'Not registered: {", ".join(unknown)}')
        for addon in names:
            if pipeline(addon) != 'master':
                skipped.append(addon); continue
            export_master(addon); exported.append(addon)

    approved = DESIGN / 'ApprovedOverview.png'
    manifest = {'date': '2026-10-14', 'updated': '2026-12-10',
        'source_sha256': hashlib.sha256(approved.read_bytes()).hexdigest(),
        'master_type': 'RGBA bitmap', 'master_size': 312, 'default_game_texture_size': 64,
        'sizes': list(SIZES), 'assets': {addon: manifest_entry(addon) for addon in REGISTRY}, 'changed_files': []}
    (DESIGN / 'Manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
    build_preview()
    print(f'Exported {len(exported)} addon asset set(s){": " + ", ".join(exported) if exported else ""}; archives unchanged.')
    if skipped:
        print('Skipped (external pipeline, run their export-final.cjs instead): ' + ', '.join(skipped))
    print(f'Manifest lists {len(REGISTRY)} addons.')


if __name__ == '__main__':
    main()
