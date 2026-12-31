#!/usr/bin/env python3
"""Generate the YiboMounts Forever mount catalog from the ATT coverage report.

Research input (never shipped):
  YiboMounts/_NonRelease/Data/forever-att-coverage.json
    ATT commit 715ebd74ac58, wago build 1.60.1.71346, 139 client mounts.
  The git-ignored ATT cache (db/Camelot + .contrib comments + wago CSVs) is
  re-read so NPC names, map names, reputation and cost survive; the coverage
  JSON keeps those only as display strings.

Hand overrides (applied last, win over ATT):
  YiboMounts/_NonRelease/Data/forever-mounts-overrides.json

Outputs:
  YiboMounts/_NonRelease/Data/forever-mounts.json   (source of truth)
  YiboMounts/Forever/Data/MountCatalog.lua          (runtime, schema 1)

Nothing here copies ATT text into the runtime file. Paths are our own
zone/NPC facts; the Lua header carries the MIT attribution.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import att_forever_mount_report as att  # noqa: E402

TOOL_DIR = Path(__file__).resolve().parent
MOUNTS_DIR = TOOL_DIR.parent.parent
DEFAULT_COVERAGE = MOUNTS_DIR / "_NonRelease" / "Data" / "forever-att-coverage.json"
DEFAULT_OVERRIDES = MOUNTS_DIR / "_NonRelease" / "Data" / "forever-mounts-overrides.json"
DEFAULT_JSON = MOUNTS_DIR / "_NonRelease" / "Data" / "forever-mounts.json"
DEFAULT_LUA = MOUNTS_DIR / "Forever" / "Data" / "MountCatalog.lua"
DEFAULT_CACHE = MOUNTS_DIR / "_NonRelease" / "Data" / "att-cache"
DEFAULT_NAMES = MOUNTS_DIR / "_NonRelease" / "Data" / "forever-names-zhCN.json"

ATT_COMMIT = "715ebd74ac58b852ee6fe3d1162e8c69843ad45a"
WAGO_BUILD = "1.60.1.71346"
CATALOG_VERSION = "forever-0.3.0"
GENERATED_ON = "2026-12-25"

# ATT reputation thresholds -> schema standing tokens (Locale STANDING_*).
STANDING = [(42000, "EXALTED"), (21000, "REVERED"), (9000, "HONORED"), (3000, "FRIENDLY"), (0, "NEUTRAL")]
SIDE = {1: "horde", 2: "alliance"}

SKIP_HEADERS = {-58, -732}  # "商人" / continent group: not a place the player walks to

def standing_of(value: int) -> str:
    for threshold, name in STANDING:
        if value >= threshold:
            return name
    return "NEUTRAL"


def split_npc(comment: str | None) -> tuple[str | None, str | None]:
    """'Ogunaro Wolfrunner <Kennel Master>' -> (name, title)."""
    if not comment:
        return None, None
    text = comment.strip()
    title = None
    match = re.search(r"\s*<([^>]+)>\s*$", text)
    if match:
        title = match.group(1).strip()
        text = text[: match.start()].strip()
    text = re.sub(r"\s*\[[^\]]*\]\s*", " ", text).strip()
    # Multi-version comments: "Raider Bork <War Mount Quartermaster> / Raider Bork".
    if " / " in text:
        text = text.split(" / ")[0]
        text = re.sub(r"\s*<[^>]*>\s*", " ", text).strip()
    return (text or None), title


class Facts:
    """Names and chains re-read from the git-ignored ATT cache."""

    def __init__(self, cache: Path, names_path: Path = DEFAULT_NAMES) -> None:
        base = cache / ATT_COMMIT
        # Hand-maintained zhCN names (B-006): wago Creature-zhCN only carries
        # client-cached creatures, so vendor NPCs, quests and instances fall
        # back to English without this table.
        table = json.loads(names_path.read_text(encoding="utf-8")) if names_path.exists() else {}
        self.names = {kind: {int(k): v for k, v in table.get(kind, {}).items() if not k.startswith("_")}
                      for kind in ("npc", "quest", "instance")}
        self.preferred_vendor = {int(k): int(v["npc"])
                                 for k, v in table.get("preferredVendorNpcByReputation", {}).items()
                                 if not k.startswith("_")}
        self.missing: set[tuple[str, int]] = set()
        self.pending: set[tuple[str, int]] = set()
        lua = att.find_lua(None)
        camelot = att.load_db(lua, base / "db" / "Camelot", with_locale=True)
        names, _files = att.scan_contrib(base / ".contrib" / ".db" / "forever")
        wago = cache / "wago" / WAGO_BUILD
        uimap_rows = att.read_csv(wago / "UiMap-zhCN.csv")
        self.uimap = {int(row["ID"]): row["Name_lang"] for row in uimap_rows}
        self.uimap_type = {int(row["ID"]): int(row["Type"] or -1) for row in uimap_rows}
        self.creature = {int(row["ID"]): row["Name_lang"] for row in att.read_csv(wago / "Creature-zhCN.csv")}
        self.classes = {int(row["ID"]): row["Name_lang"] for row in att.read_csv(wago / "ChrClasses-zhCN.csv")}
        self.faction = {int(row["ID"]): row["Name_lang"] for row in att.read_csv(wago / "Faction-zhCN.csv")}
        self.resolver = att.Resolver(camelot, wago, names)
        self.comments = names
        self.by_spell: dict[int, list[dict]] = {}
        for node in camelot["nodes"]:
            if node["node"].get("_k") == "Mount":
                self.by_spell.setdefault(int(node["node"]["_id"]), []).append(node)

    def zh_name(self, kind: str, ident: int, fallback: str | None = None) -> str | None:
        """zhCN name: hand table first, then the wago fallback. Records gaps."""
        entry = self.names[kind].get(ident)
        if entry and entry.get("zhCN"):
            return entry["zhCN"]
        if fallback:
            return fallback
        (self.pending if entry and entry.get("pending") else self.missing).add((kind, ident))
        return None

    def npc_names(self, npc_id: int) -> dict:
        zh = self.zh_name("npc", npc_id, self.creature.get(npc_id) or None)
        name_en, title_en = split_npc(self.comments.get(("n", npc_id)))
        record = {"id": npc_id, "nameEn": name_en, "nameZh": zh}
        if title_en:
            record["titleEn"] = title_en
        if not zh:
            record["nameZhGap"] = True
        return record

    def npc_label(self, npc_id: int) -> dict:
        names = self.npc_names(npc_id)
        en = names["nameEn"] or f"NPC {npc_id}"
        return {"enUS": en, "zhCN": names["nameZh"] or en}

    def class_label(self, class_id: int) -> dict:
        zh = self.classes.get(class_id)
        en = self.comments.get(("c", class_id)) or (zh or f"Class {class_id}")
        return {"enUS": en, "zhCN": zh or en}

    def quest_label(self, quest_id: int) -> dict:
        en = self.comments.get(("q", quest_id)) or f"Quest {quest_id}"
        return {"enUS": en, "zhCN": self.zh_name("quest", quest_id) or en}

    def instance_zh(self, instance_id: int, fallback: str | None) -> str | None:
        return self.zh_name("instance", instance_id, fallback)

    def encounter_label(self, encounter_id: int, npc_id: int | None) -> dict:
        en = self.comments.get(("e", encounter_id))
        if not en and npc_id:
            en = split_npc(self.comments.get(("n", npc_id)))[0]
        en = en or f"Encounter {encounter_id}"
        zh = self.zh_name("npc", npc_id, self.creature.get(npc_id) or None) if npc_id else None
        return {"enUS": en, "zhCN": zh or en}


def labels(en: str, zh: str | None = None) -> dict:
    return {"enUS": en, "zhCN": zh or en}


def zone_nodes(chain: list[dict], facts: Facts) -> list[dict]:
    nodes = []
    for entry in chain:
        kind, ident = entry["_k"], entry["_id"]
        if kind == "Map":
            zh = facts.uimap.get(ident)
            if zh:
                node = {"kind": "zone", "refID": ident, "labels": labels(zh, zh)}
                # UiMap Type 2 = continent. Context only; the compact tooltip
                # drops it when a deeper zone follows (B-006).
                if facts.uimap_type.get(ident) == 2:
                    node["role"] = "continent"
                nodes.append(node)
        elif kind == "Instance":
            zh = facts.instance_zh(ident, facts.uimap.get(entry.get("mapID") or -1))
            en = facts.comments.get(("inst", ident))
            if zh or en:
                nodes.append({"kind": "instance", "refID": ident, "labels": labels(en or zh, zh or en)})
    return nodes


def build_source(spell_id: int, index: int, occurrence: dict, facts: Facts) -> dict:
    node, chain, category = occurrence["node"], occurrence["chain"], occurrence["category"]
    derived = att.derive(occurrence, facts.resolver)
    hint = derived["sourceTypeHint"]
    if hint not in {"reputation_vendor", "vendor", "pvp_vendor", "quest", "boss_drop", "class_reward", "promotion"}:
        return None

    path: list[dict] = []
    requirements: dict = {}
    npc_record = None

    if hint == "class_reward":
        class_node = next((c for c in chain if c["_k"] == "CharacterClass"), None)
        if class_node:
            path.append({"kind": "class", "refID": class_node["_id"], "labels": facts.class_label(class_node["_id"])})
        else:
            path.append({"kind": "class", "labels": labels("Class mount", "职业坐骑")})
    elif hint == "quest":
        path.extend(zone_nodes(chain, facts))
        quest_node = next((c for c in reversed(chain) if c["_k"] == "Quest"), None)
        if quest_node:
            path.append({"kind": "quest", "refID": quest_node["_id"], "labels": facts.quest_label(quest_node["_id"])})
            requirements["questID"] = quest_node["_id"]
    elif hint == "boss_drop":
        path.extend(zone_nodes(chain, facts))
        encounter = next((c for c in reversed(chain) if c["_k"] == "Encounter"), None)
        if encounter:
            npc_id = encounter.get("npcID")
            path.append({"kind": "npc", "refID": npc_id or encounter["_id"],
                         "labels": facts.encounter_label(encounter["_id"], npc_id)})
            if npc_id:
                npc_record = facts.npc_names(npc_id)
    elif hint == "promotion":
        # Display path comes from the manual override; keep a neutral placeholder
        # so a promotion that is not overridden still renders something factual.
        path.append({"kind": "promotion", "labels": labels("Promotion", "促销")})
    else:
        path.extend(zone_nodes(chain, facts))
        npc_node = next((c for c in reversed(chain) if c["_k"] == "NPC"), None)
        if npc_node:
            npc_record = facts.npc_names(npc_node["_id"])
            path.append({"kind": "npc", "refID": npc_node["_id"], "labels": facts.npc_label(npc_node["_id"])})
        rep = node.get("minReputation") or next((c.get("minReputation") for c in reversed(chain) if c.get("minReputation")), None)
        if rep:
            faction_id, value = int(rep[0]), int(rep[1])
            requirements["reputation"] = {
                "factionID": faction_id,
                "standing": standing_of(value),
                "factionName": {"enUS": facts.faction.get(faction_id) or f"Faction {faction_id}",
                                "zhCN": facts.faction.get(faction_id) or f"Faction {faction_id}"},
            }

    cost = node.get("cost")
    if isinstance(cost, (int, float)) and cost > 0:
        requirements["costs"] = [{"type": "money", "amountCopper": int(cost)}]
    elif isinstance(cost, list):
        costs = []
        for entry in cost:
            if isinstance(entry, list) and len(entry) >= 3 and entry[0] == "i":
                costs.append({"type": "item", "itemID": int(entry[1]), "amount": int(entry[2])})
            elif isinstance(entry, list) and len(entry) >= 3 and entry[0] == "c":
                costs.append({"type": "currency", "currencyID": int(entry[1]), "amount": int(entry[2])})
        if costs:
            requirements["costs"] = costs

    side = node.get("r") or next((c.get("r") for c in reversed(chain) if c.get("r")), None)
    faction = SIDE.get(side, "neutral") if side else "neutral"

    if not path:
        path.append({"kind": "custom", "labels": labels("Source pending", "来源待补")})

    source = {
        "sourceID": f"att-{index}",
        "type": hint,
        "priority": 100 - index,
        "active": True,
        "availability": "unknown",
        "evidence": "ATT",
        "faction": faction,
        "path": path,
        "requirements": requirements,
    }
    if npc_record:
        npc_record["locations"] = [n["refID"] for n in path if n["kind"] in ("zone", "instance")]
        npc_record["faction"] = faction
        if requirements.get("reputation"):
            npc_record["reputationFactionID"] = requirements["reputation"]["factionID"]
        source["npc"] = npc_record
    source["restrictions"] = derived["restrictions"]
    source["markers"] = derived["markers"]
    if node.get("itemID"):
        source["itemID"] = node["itemID"]
    return source


def classify(row: dict) -> str:
    if row["status"] != "missing":
        return "covered"
    reason = row.get("missingReason") or ""
    if reason.startswith("Forever"):
        return "forever_new"
    if "注释" in reason:
        return "commented"
    if "移除" in reason:
        return "removed"
    if "从未实装" in reason or "NYI" in reason:
        return "nyi"
    return "legacy"


def prefer_capital_vendor(sources: list[dict], facts: Facts) -> list[dict]:
    """Move the capital-city vendor to the front (user decision 2026-12-25).

    ATT lists every breeder selling the same mount in arbitrary order; the
    first source becomes primarySourceID, which the tooltip shows when it
    folds equivalent vendors into one line. Priorities follow the new order.
    """
    def rank(source: dict) -> int:
        rep = source.get("requirements", {}).get("reputation") or {}
        preferred = facts.preferred_vendor.get(rep.get("factionID"))
        npc = (source.get("npc") or {}).get("id")
        return 0 if preferred is not None and npc == preferred else 1

    ordered = sorted(sources, key=rank)  # stable: ATT order otherwise
    for position, source in enumerate(ordered):
        source["priority"] = 100 - (position + 1)
    return ordered


def build_mount(row: dict, facts: Facts) -> tuple[dict, str]:
    spell_id = row["spellID"]
    bucket = classify(row)
    occurrences = facts.by_spell.get(spell_id, [])

    if bucket == "covered":
        sources = [source for i, occ in enumerate(occurrences, start=1)
                   if (source := build_source(spell_id, i, occ, facts)) is not None
                   and not source["markers"].get("u") and not source["markers"].get("rwp")]
        sources = prefer_capital_vendor(sources, facts)
        bucket = "auto" if sources else "unknown"
        status = "unverified" if sources else "unknown"
    elif bucket == "forever_new":
        sources = []
        status = "unknown"
        bucket = "unknown"
    else:
        sources = []
        status = "unknown"

    mount = {
        "mountKey": f"forever-{spell_id}",
        "status": status,
        "bucket": bucket,
        "ids": {"spellIDs": [spell_id], "mountJournalID": row["mountID"]},
        "identity": {"names": {"enUS": row["nameEn"], "zhCN": row["nameZh"]}},
        "sources": sources,
    }
    if sources:
        mount["primarySourceID"] = sources[0]["sourceID"]
    if row.get("teachingItemIDs"):
        mount["ids"]["itemIDs"] = list(row["teachingItemIDs"])
    return mount, bucket


def apply_override(mount: dict, override: dict) -> dict:
    """Override wins. A provided `sources` list replaces the generated one."""
    merged = dict(mount)
    for key, value in override.items():
        if key == "sources":
            merged["sources"] = value
            if value:
                merged["primarySourceID"] = value[0]["sourceID"]
            else:
                merged.pop("primarySourceID", None)
        elif key != "mountKey":
            merged[key] = value
    return merged


def lua_quote(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def lua_value(value, indent: int = 0) -> str:
    pad = " " * indent
    child = " " * (indent + 2)
    if value is None:
        return "nil"
    if value is True:
        return "true"
    if value is False:
        return "false"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return lua_quote(value)
    if isinstance(value, list):
        if not value:
            return "{}"
        return "{\n" + ",\n".join(child + lua_value(v, indent + 2) for v in value) + ",\n" + pad + "}"
    if isinstance(value, dict):
        if not value:
            return "{}"
        lines = []
        for key in value:
            rendered = lua_value(value[key], indent + 2)
            if isinstance(key, int):
                lines.append(f"{child}[{key}] = {rendered}")
            elif re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", str(key)):
                lines.append(f"{child}{key} = {rendered}")
            else:
                lines.append(f"{child}[{lua_quote(str(key))}] = {rendered}")
        return "{\n" + ",\n".join(lines) + ",\n" + pad + "}"
    raise TypeError(type(value))


def runtime_record(mount: dict) -> dict:
    record = {
        "status": mount["status"],
        "ids": {k: v for k, v in mount["ids"].items() if k != "spellIDs"},
        "identity": mount["identity"],
        "sources": mount["sources"],
    }
    if mount.get("primarySourceID"):
        record["primarySourceID"] = mount["primarySourceID"]
    return record


def journal_lua(catalog: dict) -> str:
    # Source records already live in MountCatalog; never widen the tooltip index.
    missing = [dict(runtime_record(m), ids=m['ids']) for m in catalog['mounts'] if not m['sources']]
    return ('-- Generated by generate_forever_catalog.py from forever-mounts.json; see MountCatalog.lua for provenance.\n'
            'local _, NS = ...\nNS.JournalGaps = ' + lua_value(missing) + '\n')


def write_lua(catalog: dict, path: Path, license_text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.with_name('JournalGaps.lua').write_text(journal_lua(catalog), encoding='utf-8', newline='\n')
    mounts = {}
    index = {}
    for mount in catalog["mounts"]:
        if not mount["sources"]:
            continue
        mounts[mount["mountKey"]] = runtime_record(mount)
        for spell_id in mount["ids"]["spellIDs"]:
            index[spell_id] = mount["mountKey"]
    data = {
        "schemaVersion": 1,
        "catalogVersion": catalog["catalogVersion"],
        "mounts": mounts,
        "mountKeyBySpellID": dict(sorted(index.items())),
    }
    header = (
        "-- GENERATED FILE — DO NOT EDIT.\n"
        "-- Source: YiboMounts/_NonRelease/Data/forever-mounts.json\n"
        "-- Generator: YiboMounts/_NonRelease/Tools/generate_forever_catalog.py\n"
        f"-- ATT commit: {catalog['provenance']['attCommit']} (MIT License, Copyright (c) 2026 AllTheThings WoW Addon)\n"
        f"-- wago.tools build: {catalog['provenance']['wagoBuild']}\n"
        f"-- Generated: {catalog['provenance']['generatedOn']}\n"
        "-- Facts (IDs, zones, NPCs, reputation, cost) derived from ATT; display text is YiboMounts' own.\n"
        + "".join((f"-- {line}\n" if line else "--\n") for line in license_text.splitlines())
        + "local _, NS = ...\n\n"
    )
    path.write_text(header + "NS.Data = " + lua_value(data) + "\n", encoding="utf-8", newline="\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--coverage", type=Path, default=DEFAULT_COVERAGE)
    parser.add_argument("--overrides", type=Path, default=DEFAULT_OVERRIDES)
    parser.add_argument("--cache", type=Path, default=DEFAULT_CACHE)
    parser.add_argument("--json", type=Path, default=DEFAULT_JSON)
    parser.add_argument("--lua", type=Path, default=DEFAULT_LUA)
    args = parser.parse_args()

    coverage = json.loads(args.coverage.read_text(encoding="utf-8"))
    if coverage["att"]["commit"] != ATT_COMMIT or coverage["wago"]["build"] != WAGO_BUILD:
        print("error: coverage file is not the pinned ATT commit / wago build", file=sys.stderr)
        return 1
    overrides = json.loads(args.overrides.read_text(encoding="utf-8"))
    by_key = {entry["mountKey"]: entry for entry in overrides.get("mounts", [])}

    facts = Facts(args.cache)
    mounts = []
    counts: dict[str, int] = {}
    for row in coverage["rows"]:
        mount, bucket = build_mount(row, facts)
        override = by_key.pop(mount["mountKey"], None)
        if override:
            mount = apply_override(mount, override)
            mount["bucket"] = override.get("bucket", mount["bucket"])
            bucket = mount["bucket"]
        mounts.append(mount)
        counts[bucket] = counts.get(bucket, 0) + 1
    if by_key:
        print("error: overrides with no client mount: " + ", ".join(sorted(by_key)), file=sys.stderr)
        return 1
    if facts.missing:
        gaps = ", ".join(f"{kind}:{ident}" for kind, ident in sorted(facts.missing))
        print("error: no zhCN name for " + gaps + "; add it (or a pending entry) to "
              + DEFAULT_NAMES.name, file=sys.stderr)
        return 1
    if facts.pending:
        print("pending zhCN names (English shown): "
              + ", ".join(f"{kind}:{ident}" for kind, ident in sorted(facts.pending)))

    catalog = {
        "schemaVersion": 1,
        "catalogVersion": CATALOG_VERSION,
        "target": {"flavor": "FOREVER", "interface": 16001},
        "provenance": {
            "attCommit": ATT_COMMIT,
            "attLicense": "MIT License, Copyright (c) 2026 AllTheThings WoW Addon",
            "wagoBuild": WAGO_BUILD,
            "clientRows": coverage["client"]["rows"],
            "generatedOn": GENERATED_ON,
            "names": DEFAULT_NAMES.name,
            "overrides": str(args.overrides.relative_to(MOUNTS_DIR)).replace("\\", "/"),
        },
        "counts": dict(sorted(counts.items())),
        "mounts": mounts,
    }
    args.json.parent.mkdir(parents=True, exist_ok=True)
    args.json.write_text(json.dumps(catalog, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    license_text = (args.cache / ATT_COMMIT / "LICENSE").read_text(encoding="utf-8")
    write_lua(catalog, args.lua, license_text)
    print("counts " + " ".join(f"{k}={v}" for k, v in sorted(counts.items())))
    print(f"mounts {len(mounts)}; wrote {args.json.name} and {args.lua.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
