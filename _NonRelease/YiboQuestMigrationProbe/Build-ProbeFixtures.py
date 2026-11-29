from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

probe_root = Path(__file__).resolve().parent
legacy = probe_root.parent / "YiboQuestLegacyProbe"
output = probe_root.parent / "YQB-MigrationFixtures"
output.mkdir(exist_ok=True)

for target in ("Mists", "Forever"):
    old_manifest = (legacy / f"{legacy.name}_{target}.toc").read_text(encoding="utf-8")
    bridge = (old_manifest.replace("Phase: seed", "Phase: bridge")
              .replace("LoadOnDemand: 0", "LoadOnDemand: 1")
              .replace("Legacy.lua", "Bridge.lua"))
    seed = (bridge.replace("Phase: bridge", "Phase: seed")
            .replace("LoadOnDemand: 1", "LoadOnDemand: 0")
            .replace("Bridge.lua", "Legacy.lua"))
    new_manifest = (probe_root / f"{probe_root.name}_{target}.toc").read_bytes()
    for phase, manifest in (("seed", seed), ("bridge", bridge)):
        path = output / f"{target}-{phase}-probe.zip"
        with ZipFile(path, "w", ZIP_DEFLATED) as archive:
            archive.writestr(f"{legacy.name}/{legacy.name}.toc", manifest)
            script = "Legacy.lua" if phase == "seed" else "Bridge.lua"
            archive.write(legacy / script, f"{legacy.name}/{script}")
            if phase == "bridge":
                archive.writestr(f"{probe_root.name}/{probe_root.name}.toc", new_manifest)
                archive.write(probe_root / "Probe.lua", f"{probe_root.name}/Probe.lua")
        with ZipFile(path) as archive:
            assert archive.testzip() is None
            assert len(archive.namelist()) == (2 if phase == "seed" else 4)
        print(path)
