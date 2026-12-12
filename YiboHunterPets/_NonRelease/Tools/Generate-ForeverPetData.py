"""Generate YiboHunterPets/Forever/Data.lua from public pet ability sources.

Layer order (first source that has a value wins):
  1. Tamed (MIT)            pet level, training points, learning families, teaching beast details
  2. AllTheThings (MIT)     full rank list, source kind, teaching beast IDs
  3. Client DB2 (wago.tools) pet level (SpellLevels), training points (SkillLineAbility),
                            family skill lines (CreatureFamily + SkillLineAbility), family icons and names
  4. pfQuest (MIT)          teaching beast names (enUS, zhCN, zhTW)
  5. In game                anything still missing stays nil and is read at runtime

The script refuses to write output when the measured probe values below do not
match, because the training point column in SkillLineAbility has no official name.
Downloads go to ./cache (gitignored), which is deleted when the run ends.

Coordinates stay in Tamed's 0-100 scale. Each beast keeps up to MAX_POINTS
representative points; the first is the spawn point nearest the centroid.

Usage:  python YiboHunterPets/_NonRelease/Tools/Generate-ForeverPetData.py
"""
import csv
import io
import json
import os
import re
import shutil
import sys
import urllib.request

BUILD = "1.60.1.71309"
TAMED = "moody/Tamed"
ATT = "ATTWoWAddon/AllTheThings"
PFQUEST = "shagu/pfQuest"
ATT_FILE = ".contrib/.db/forever/character/hunter/beast%20training.lua"
TP_COLUMN = "Field_5_5_4_67090_014_1"
GENERIC_LINE = "270"  # "Pet - Generic": every hunter family
MAX_POINTS = 8
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "Forever", "Data.lua"))
SOURCES = os.path.join(HERE, "Generate-ForeverPetData.sources.txt")
CACHE = os.path.join(HERE, "cache")

# Measured in the Forever client with the skill probe (71309/71346): spell -> (pet level, training points).
PROBE = {2649: (1, 0), 4187: (1, 5), 16827: (1, 1), 24545: (1, 1), 16828: (8, 4),
         4188: (12, 10), 24549: (12, 5), 1742: (5, 8), 14916: (10, None)}
# Hunter "teach" spells observed in game; the generator also derives these from SpellEffect.
PROBE_TEACH = {1742: 1747, 16828: 2981, 16827: 2980}
# A Strigid Hunter (bird of prey) learned Cower 1 and Claw 2 in the probe; Natural Armor is a trainer skill.
PROBE_FAMILY = {1742: ("cat", "bat", "birdofprey"), 16828: ("birdofprey", "cat"), 24545: "all"}
PROBE_NAMES = {2042: ("Nightsaber", "夜刃豹", "夜刃豹"), 1997: ("Strigid Hunter", "巨翼猎枭", "巨翼獵梟")}
UA = {"User-Agent": "YiboHunterPets-generator"}


def fetch(url, name):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, name)
    if not os.path.exists(path):
        data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180).read()
        with open(path, "wb") as handle:
            handle.write(data)
    with open(path, "rb") as handle:
        return handle.read().decode("utf-8")


def head(repo):
    data = json.loads(fetch(f"https://api.github.com/repos/{repo}/commits?per_page=1",
                            repo.replace("/", "_") + "_head.json"))
    return data[0]["sha"]


def db2(table, locale=None):
    suffix = f"&locale={locale}" if locale else ""
    text = fetch(f"https://wago.tools/db2/{table}/csv?build={BUILD}{suffix}", f"{table}-{BUILD}-{locale or 'enUS'}.csv")
    return list(csv.DictReader(io.StringIO(text)))


def tamed(sha, path):
    return json.loads(fetch(f"https://raw.githubusercontent.com/{TAMED}/{sha}/{path}",
                            "tamed_" + path.replace("/", "_")))


def pfquest_units(sha, locale):
    text = fetch(f"https://raw.githubusercontent.com/{PFQUEST}/{sha}/db/{locale}/units.lua", f"pfquest_units_{locale}.lua")
    pattern = re.compile(r'^\s*\[(\d+)\]\s*=\s*"((?:[^"\\]|\\.)*)",?\s*$', re.M)
    return {int(npc): name for npc, name in pattern.findall(text)}


def merge(base, patch):
    for key, value in patch.items():
        if isinstance(value, dict) and isinstance(base.get(key), dict):
            merged = dict(base[key])
            merged.update(value)
            base[key] = merged
        else:
            base[key] = value
    return base


def family_key(name):
    return re.sub(r"[^a-z]", "", name.lower())


def lua_string(value):
    if value is None:
        return "nil"
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def representative(coords):
    """Up to MAX_POINTS spread-out points: centroid-nearest first, then farthest-point sampling."""
    points = [(round(float(x), 1), round(float(y), 1)) for x, y in coords if x is not None and y is not None]
    points = list(dict.fromkeys(points))
    if len(points) <= 1:
        return points
    cx = sum(p[0] for p in points) / len(points)
    cy = sum(p[1] for p in points) / len(points)
    chosen = [min(points, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2)]
    while len(chosen) < min(MAX_POINTS, len(points)):
        best = max((p for p in points if p not in chosen),
                   key=lambda p: min((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 for q in chosen))
        chosen.append(best)
    return chosen


def run():
    tamed_sha, att_sha, pf_sha = head(TAMED), head(ATT), head(PFQUEST)

    # Layer 1: Tamed abilities, families and NPCs (Forever patches over Vanilla).
    abilities = merge(tamed(tamed_sha, "database/abilities/vanilla.json"),
                      tamed(tamed_sha, "database/abilities/forever.json"))
    tamed_families = merge(tamed(tamed_sha, "database/families/vanilla.json"),
                           tamed(tamed_sha, "database/families/forever.json"))
    tamed_rank = {}
    for ability in abilities.values():
        for rank in ability.get("ranks", []):
            tamed_rank[rank["spell_id"]] = rank
    tree = json.loads(fetch(f"https://api.github.com/repos/{TAMED}/git/trees/{tamed_sha}?recursive=1",
                            "tamed_tree.json"))
    npcs = {}
    for flavor in ("vanilla", "forever"):
        for item in tree["tree"]:
            match = re.match(rf"database/npcs/{flavor}/(\d+)\.json$", item["path"])
            if match:
                record = tamed(tamed_sha, item["path"])
                npcs[int(match.group(1))] = merge(npcs.get(int(match.group(1)), {}), record)

    # Layer 2: AllTheThings Forever beast training.
    att = fetch(f"https://raw.githubusercontent.com/{ATT}/{att_sha}/{ATT_FILE}", "att_beast_training.lua")
    ranks, order = {}, []
    pattern = re.compile(r"\{\s*recipeID\s*=\s*(\d+),\s*--\s*([^\[\n]+?)\s*\[Rank (\d+)\](.*?)\n\t\t\}", re.S)
    for spell, name, rank, body in pattern.findall(att):
        teachers = []
        block = re.search(r"crs\s*=\s*\{(.*?)\}", body, re.S)
        if block:
            teachers = [int(value) for value in re.findall(r"^\s*(\d+),", block.group(1), re.M)]
        key = re.sub(r"[^a-z]", "", name.lower())
        if key not in order:
            order.append(key)
        ranks[int(spell)] = {"ability": key, "name": name.strip(), "rank": int(rank), "teachers": teachers}

    # Layer 3: client DB2.
    spell_level = {int(row["SpellID"]): int(row["SpellLevel"]) for row in db2("SpellLevels")
                   if row["DifficultyID"] == "0"}
    skill_rows = db2("SkillLineAbility")
    if TP_COLUMN not in skill_rows[0]:
        sys.exit(f"SkillLineAbility no longer has {TP_COLUMN}; re-check the training point column")
    points = {}
    rank_lines = {}
    for row in skill_rows:
        value = row[TP_COLUMN]
        if value not in ("", "0"):
            points.setdefault(int(row["Spell"]), set()).add(int(value))
        rank_lines.setdefault(int(row["Spell"]), set()).add(row["SkillLine"])
    teach = {}
    for row in db2("SpellEffect"):
        if row["Effect"] == "36" and row["EffectTriggerSpell"] not in ("", "0"):
            teach.setdefault(int(row["EffectTriggerSpell"]), int(row["SpellID"]))

    # Families: hunter families are the ones Tamed knows; DB2 gives IDs, icons, names and skill lines.
    family_rows = {loc: db2("CreatureFamily", None if loc == "enUS" else loc) for loc in ("enUS", "zhCN", "zhTW")}
    localized = {loc: {row["ID"]: row["Name_lang"] for row in rows} for loc, rows in family_rows.items()}
    families, line_family = {}, {}
    for row in family_rows["enUS"]:
        key = family_key(row["Name_lang"])
        if key in tamed_families and row["SkillLine_1"] == GENERIC_LINE:
            families[key] = {"id": int(row["ID"]), "icon": int(row["IconFileID"]),
                             "en": row["Name_lang"], "zhCN": localized["zhCN"].get(row["ID"]),
                             "zhTW": localized["zhTW"].get(row["ID"])}
            line_family[row["SkillLine_0"]] = key
    missing_families = sorted(set(tamed_families) - set(families))
    if missing_families:
        sys.exit(f"Tamed families without a client CreatureFamily row: {missing_families}")
    # Some families have an extra "Pet - <Family>" skill line (Forever bat: 3015).
    for row in db2("SkillLine"):
        match = re.match(r"^Pet - (.+)$", row["DisplayName_lang"] or "")
        if match and row["ID"] != GENERIC_LINE and family_key(match.group(1)) in families:
            line_family.setdefault(row["ID"], family_key(match.group(1)))

    def client_families(spell):
        lines = rank_lines.get(spell, set())
        if GENERIC_LINE in lines:
            return "all"
        found = sorted({line_family[line] for line in lines if line in line_family})
        return found or None

    # Layer 4: pfQuest names.
    names = {loc: pfquest_units(pf_sha, loc) for loc in ("enUS", "zhCN", "zhTW")}

    # Validate against measured values before writing anything.
    for spell, (level, cost) in PROBE.items():
        source = tamed_rank.get(spell, {})
        got_level = source.get("pet_level", spell_level.get(spell))
        got_cost = source.get("training_cost")
        if got_cost is None and len(points.get(spell, ())) == 1:
            got_cost = next(iter(points[spell]))
        if got_cost is None and spell in spell_level and spell not in points:
            got_cost = 0
        if got_level != level or (cost is not None and got_cost != cost):
            sys.exit(f"probe mismatch for {spell}: expected {(level, cost)}, got {(got_level, got_cost)}")
    for spell, hunter in PROBE_TEACH.items():
        if teach.get(spell) != hunter:
            sys.exit(f"teach spell mismatch for {spell}: expected {hunter}, got {teach.get(spell)}")
    for npc, expected in PROBE_NAMES.items():
        got = (names["enUS"].get(npc), names["zhCN"].get(npc), names["zhTW"].get(npc))
        if got != expected:
            sys.exit(f"pfQuest name mismatch for {npc}: expected {expected}, got {got}")

    # Learning families per rank: Tamed learned_by (per ability) first, then the client skill lines.
    family_sets, set_index, family_from, disagreements = [], {}, {}, []
    rank_set = {}
    for spell, entry in ranks.items():
        learned_by = abilities.get(entry["ability"], {}).get("learned_by") or []
        client = client_families(spell)
        if learned_by:
            chosen, source = tuple(sorted(learned_by)), "t"
            if client is not None and client != "all" and set(client) != set(learned_by) \
                    or client == "all":
                disagreements.append((entry["ability"], entry["rank"], sorted(learned_by), client))
        elif client is not None:
            chosen, source = ("all" if client == "all" else tuple(client)), "c"
        else:
            sys.exit(f"no learning families for {spell} ({entry['ability']} {entry['rank']})")
        if chosen not in set_index:
            family_sets.append(chosen)
            set_index[chosen] = len(family_sets)
        rank_set[spell] = set_index[chosen]
        family_from[spell] = source
    for spell, expected in PROBE_FAMILY.items():
        chosen = family_sets[rank_set[spell] - 1]
        if expected == "all":
            if chosen != "all":
                sys.exit(f"family check failed for {spell}: expected all, got {chosen}")
        elif chosen != "all" and not set(expected) <= set(chosen):
            sys.exit(f"family check failed for {spell}: expected {expected} in {chosen}")

    lines = [
        "-- Generated by _NonRelease/Tools/Generate-ForeverPetData.py. Do not edit by hand.",
        f"-- Client {BUILD}. Tamed {tamed_sha[:12]} (MIT), AllTheThings {att_sha[:12]} (MIT),",
        f"-- pfQuest {pf_sha[:12]} (MIT), client DB2 via wago.tools.",
        "-- Source letters: t = Tamed, a = AllTheThings, c = client data, nil = read in game.",
        "-- Coordinates are Tamed's 0-100 map scale; the first point is nearest the spawn centroid.",
        "local _, Addon = ...",
        "",
        "local data = {",
        f'    build = "{BUILD}",',
        "    -- [petSpellID] = { ability, rank, source, petLevel, trainingPoints, hunterSpellID, teachers,",
        "    --                  levelFrom, pointsFrom, familySet, familiesFrom }",
        "    ranks = {",
    ]
    stats = {"t": 0, "c": 0, "missing": 0}
    teachers_used = set()
    for spell in sorted(ranks, key=lambda s: (order.index(ranks[s]["ability"]), ranks[s]["rank"])):
        entry = ranks[spell]
        source = tamed_rank.get(spell)
        level = source and source.get("pet_level")
        level_from = "t" if level else None
        if not level and spell in spell_level:
            level, level_from = spell_level[spell], "c"
        cost = source and source.get("training_cost")
        cost_from = "t" if cost is not None else None
        if cost is None and len(points.get(spell, ())) == 1:
            cost, cost_from = next(iter(points[spell])), "c"
        if cost is None and entry["ability"] == "growl":
            cost, cost_from = 0, "c"  # measured: Growl costs no training points
        stats["t" if cost_from == "t" else ("c" if cost_from else "missing")] += 1
        kind = "wild" if entry["teachers"] else "trainer"
        teachers_used.update(entry["teachers"])
        teachers = "{ " + ", ".join(str(t) for t in entry["teachers"]) + " }" if entry["teachers"] else "nil"
        lines.append(
            f'        [{spell}] = {{ "{entry["ability"]}", {entry["rank"]}, "{kind}", '
            f'{level if level else "nil"}, {cost if cost is not None else "nil"}, '
            f'{teach.get(spell, "nil")}, {teachers}, {lua_string(level_from)}, '
            f'{lua_string(cost_from)}, {rank_set[spell]}, "{family_from[spell]}" }},'
        )
    lines += ["    },", "    -- [index] = true (every hunter family) or { familyKey, ... }", "    familySets = {"]
    for chosen in family_sets:
        lines.append("        true," if chosen == "all" else "        { " + ", ".join(f'"{f}"' for f in chosen) + " },")
    lines += ["    },", "    -- [familyKey] = { creatureFamilyID, iconFileID, enUS, zhCN, zhTW }", "    families = {"]
    for key in sorted(families):
        fam = families[key]
        lines.append(f'        {key} = {{ {fam["id"]}, {fam["icon"]}, {lua_string(fam["en"])}, '
                     f'{lua_string(fam["zhCN"])}, {lua_string(fam["zhTW"])} }},')
    lines += ["    },",
              "    -- [npcID] = { family, minLevel, maxLevel, uiMapID, classification, { enUS, zhCN, zhTW },",
              "    --             { x1, y1, x2, y2, ... } }",
              "    beasts = {"]
    missing_beasts, named = [], 0
    for npc in sorted(teachers_used):
        record = npcs.get(npc) or {}
        if not record:
            missing_beasts.append(npc)
        low, _, high = str(record.get("level_range", "")).partition("-")
        high = high or low
        classification = record.get("classification")
        classification = family_key(classification) if classification else None
        beast_names = [names[loc].get(npc) for loc in ("enUS", "zhCN", "zhTW")]
        if beast_names[0] is None and record.get("name"):
            beast_names[0] = record["name"]
        if any(beast_names):
            named += 1
        coords = representative(record.get("coords") or [])
        coord_text = "{ " + ", ".join(f"{x:g}, {y:g}" for x, y in coords) + " }" if coords else "nil"
        lines.append(f'        [{npc}] = {{ {lua_string(record.get("family"))}, {low or "nil"}, {high or "nil"}, '
                     f'{record.get("ui_map_id") or "nil"}, {lua_string(classification)}, '
                     f'{{ {", ".join(lua_string(n) for n in beast_names)} }}, {coord_text} }},')
    lines += ["    },", "}", "", "Addon.Data = data", ""]

    with open(OUT, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines))
    with open(SOURCES, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join([
            "Generate-ForeverPetData.py sources (rewritten on every run)",
            f"Client build      {BUILD} (wago.tools DB2: SpellLevels, SkillLineAbility, SpellEffect, CreatureFamily, SkillLine)",
            f"Tamed             https://github.com/{TAMED} @ {tamed_sha}",
            f"AllTheThings      https://github.com/{ATT} @ {att_sha}",
            f"pfQuest           https://github.com/{PFQUEST} @ {pf_sha}",
            "",
            "Learning families where Tamed learned_by differs from the client skill lines (Tamed kept):",
            *[f"  {a} {r}: Tamed {t} / client {c}" for a, r, t, c in sorted(set(
                (a, r, tuple(t), c if isinstance(c, str) else tuple(c or ())) for a, r, t, c in disagreements))],
            "",
        ]))
    print(f"wrote {OUT}")
    print(f"ranks {len(ranks)}, abilities {len(order)}, training points from Tamed {stats['t']}, "
          f"client {stats['c']}, unknown {stats['missing']}")
    print(f"teaching beasts {len(teachers_used)}, named {named}, without Tamed details {missing_beasts}")
    print(f"families {len(families)}, family sets {len(family_sets)}, "
          f"ranks with Tamed families {sum(1 for v in family_from.values() if v == 't')}, "
          f"client families {sum(1 for v in family_from.values() if v == 'c')}")
    abilities_disagreeing = sorted({a for a, _, _, _ in disagreements})
    print(f"family disagreements (Tamed kept): {abilities_disagreeing}")
    print(f"Tamed {tamed_sha}  AllTheThings {att_sha}  pfQuest {pf_sha}")


def main():
    try:
        run()
    finally:
        shutil.rmtree(CACHE, ignore_errors=True)


if __name__ == "__main__":
    main()
