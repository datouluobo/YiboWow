"""Generate the Forever recipe metadata from pinned DB2 CSVs and audit against DF."""
import argparse
import csv
import hashlib
import json
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

BUILD = "1.60.1.71139"
PROFESSIONS = {
    129: "first-aid", 164: "blacksmithing", 165: "leatherworking", 171: "alchemy",
    182: "herbalism", 185: "cooking", 186: "mining", 197: "tailoring", 202: "engineering",
    333: "enchanting", 356: "fishing", 393: "skinning",
}
# WoW Forever quartermaster tables on Wowhead, keyed by the teaching item.
# The input records which faction offers the cheaper price, not player availability.
CENTAUR_OFFERS = {
    250979: 93, 250985: 93, 251390: 93, 251458: 93, 269901: 93, 269903: 93,
    249486: 92, 249489: 92, 252833: 92, 274491: 92, 253974: 92, 254682: 92,
}
QUARTERMASTERS = {92: 253140, 93: 253139}
TOTEM = 254432
CREATE_ITEM_EFFECTS = {24, 157}
ENCHANT_EFFECTS = {53, 54, 92, 156}
TABLES = ("SkillLine", "SkillLineAbility", "SpellEffect", "SpellReagents", "SpellLearnSpell",
          "Item", "ItemEffect", "ItemXItemEffect", "ItemAppearance", "ItemModifiedAppearance")


def read_tables(directories):
    tables, hashes = {}, {}
    for name in TABLES:
        path = next((folder / (name + ".csv") for folder in directories
                     if (folder / (name + ".csv")).is_file()), None)
        if path is None:
            raise ValueError(f"missing {name}.csv for {BUILD}")
        hashes[name] = hashlib.sha256(path.read_bytes()).hexdigest()
        with path.open(encoding="utf-8-sig", newline="") as stream:
            tables[name] = [{key: int(value) for key, value in row.items()
                             if value and value.lstrip("-").isdecimal()} for row in csv.DictReader(stream)]
    return tables, hashes


def build_catalog(tables):
    parents = {row["ID"]: row["ParentSkillLineID"] for row in tables["SkillLine"]}
    memberships = defaultdict(list)
    for row in tables["SkillLineAbility"]:
        skill = row["SkillLine"]
        while parents.get(skill):
            skill = parents[skill]
        if skill in PROFESSIONS:
            memberships[skill, row["Spell"]].append(row)

    items = {row["ID"]: row for row in tables["Item"]}
    appearance_icons = {row["ID"]: row["DefaultIconFileDataID"] for row in tables["ItemAppearance"]}
    default_icons = defaultdict(set)
    for row in tables["ItemModifiedAppearance"]:
        icon = appearance_icons.get(row["ItemAppearanceID"], 0)
        if row["ItemAppearanceModifierID"] == 0 and icon > 0:
            default_icons[row["ItemID"]].add(icon)

    products, enchantments, taught_spells = defaultdict(set), set(), defaultdict(set)
    for row in tables["SpellEffect"]:
        spell, effect, item = row["SpellID"], row["Effect"], row["EffectItemType"]
        if effect in CREATE_ITEM_EFFECTS and item > 0 and item in items:
            products[spell].add(item)
        if effect in ENCHANT_EFFECTS and row["EffectMiscValue_0"] > 0:
            enchantments.add(spell)
        if effect == 36 and row["EffectTriggerSpell"] > 0:
            taught_spells[spell].add(row["EffectTriggerSpell"])
    for row in tables["SpellLearnSpell"]:
        taught_spells[row["SpellID"]].add(row["LearnSpellID"])

    materials = defaultdict(set)
    for row in tables["SpellReagents"]:
        pairs = [(row[f"Reagent_{index}"], row[f"ReagentCount_{index}"]) for index in range(8)
                 if row[f"Reagent_{index}"] > 0]
        if pairs and all(item in items and quantity > 0 for item, quantity in pairs):
            materials[row["SpellID"]].add(tuple(sorted(pairs)))

    teaching_items = defaultdict(set)
    item_effects = {row["ID"]: row for row in tables["ItemEffect"] if row["TriggerType"] in (0, 6)}
    for row in tables["ItemXItemEffect"]:
        item, effect = row["ItemID"], item_effects.get(row["ItemEffectID"])
        if effect and item in items and items[item]["ClassID"] == 9:
            spell = effect["SpellID"]
            for recipe in taught_spells[spell]:
                teaching_items[recipe].add(item)
            if effect["TriggerType"] == 6:
                teaching_items[spell].add(item)

    catalog, applied_offers = {}, Counter()
    for (profession, spell), abilities in sorted(memberships.items()):
        output, ingredients, teachers = products[spell], materials[spell], teaching_items[spell]
        if not (output or teachers or (spell in enchantments and ingredients)):
            continue
        offers = []
        for item in sorted(teachers & CENTAUR_OFFERS.keys()):
            applied_offers[item] += 1
            for faction, npc in QUARTERMASTERS.items():
                cheap = faction == CENTAUR_OFFERS[item]
                offers.append((item, npc, faction, 5 if cheap else 8, TOTEM, 15 if cheap else 60))
        grants = [row["MinSkillLineRank"] for row in abilities if row["AcquireMethod"] == 1]
        product_icon = None
        if len(output) == 1:
            item = next(iter(output))
            product_icon = items[item]["IconFileDataID"]
            if not product_icon and len(default_icons[item]) == 1:
                product_icon = next(iter(default_icons[item]))
        catalog[profession, spell] = {
            "products": sorted(output),
            "productIcon": product_icon,
            "materials": next(iter(ingredients)) if len(ingredients) == 1 else (),
            "teachingItems": sorted(teachers),
            "grantSkill": min(grants) if grants else None,
            "vendors": offers,
        }
    if applied_offers != Counter(CENTAUR_OFFERS.keys()) or TOTEM not in items:
        raise ValueError(f"Wowhead item-to-recipe joins are missing or ambiguous: {applied_offers}")
    return catalog


def audit_df(catalog, df_folder):
    script = Path(__file__).with_name("ReadForeverProfessionReference.lua")
    result = subprocess.run(["lua", str(script), str(df_folder), *PROFESSIONS.values()],
                            check=True, capture_output=True, text=True, encoding="ascii")
    profession_ids = {slug: profession for profession, slug in PROFESSIONS.items()}
    counts = Counter()
    for line in result.stdout.splitlines():
        slug, spell, product, materials, teaching, trainers, item_sources = line.split("\t")
        key = profession_ids[slug], int(spell)
        recipe = catalog.get(key)
        counts["DF reference rows"] += 1
        if not recipe:
            continue
        counts["DF recipe matches"] += 1
        if trainers:
            recipe["trainerHints"] = sorted({int(value) for value in trainers.split(",") if int(value) > 0})
            counts["trainerHints"] += bool(recipe["trainerHints"])
        verified_offers = {(offer[0], offer[1]) for offer in recipe["vendors"]}
        hints = defaultdict(set)
        for value in filter(None, item_sources.split(",")):
            kind, item, source = value.split(":")
            pair = (int(item), int(source))
            if pair[0] in recipe["teachingItems"] and not (kind == "vendors" and pair in verified_offers):
                hints[kind].add(pair)
        for kind, pairs in hints.items():
            recipe["item" + kind.capitalize() + "Hints"] = sorted(pairs)
            counts["DF item " + kind + " hints"] += 1
        if product and int(product) > 0:
            match = int(product) in recipe["products"]
            counts["DF product agreement" if match else "DF product difference"] += 1
        if materials:
            values = tuple(sorted(tuple(map(int, pair.split(":"))) for pair in materials.split(",")))
            counts["DF material agreement" if values == recipe["materials"] else "DF material difference"] += 1
        if teaching and recipe["teachingItems"]:
            overlap = set(map(int, teaching.split(","))).intersection(recipe["teachingItems"])
            counts["DF teaching item agreement" if overlap else "DF teaching item difference"] += 1
    return counts


def apply_source_evidence(catalog, path):
    evidence = json.loads(path.read_text(encoding="utf-8"))
    trainers = {(group["professionID"], spell)
                for group in evidence["trainers"] for spell in group["spells"]}
    excluded_trainers = {(group["professionID"], spell)
                         for group in evidence.get("excludedTrainers", ()) for spell in group["spells"]}
    vendor_pairs = {(item, group["npcID"]) for group in evidence["vendors"] for item in group["items"]}
    excluded_vendors = {(item, group["npcID"])
                        for group in evidence.get("excludedVendors", ()) for item in group["items"]}
    quest_pairs = {(record["itemID"], record["questID"]) for record in evidence["quests"]}
    for key, recipe in catalog.items():
        if key in trainers and recipe.get("trainerHints"):
            recipe["trainerVerified"] = True
    counts = {"trainer recipes": sum(bool(row.get("trainerVerified")) for row in catalog.values())}
    if counts["trainer recipes"] != len(trainers):
        raise ValueError("trainer evidence does not match the catalog's reference routes")
    for key in excluded_trainers:
        recipe = catalog.get(key)
        if not recipe or not recipe.get("trainerHints") or recipe.get("trainerVerified"):
            raise ValueError(f"Excluded trainer evidence conflicts with a confirmed or missing route: {key}")
        del recipe["trainerHints"]
    counts["excluded trainer recipes"] = len(excluded_trainers)
    removed = set()
    for recipe in catalog.values():
        hints = recipe.get("itemVendorsHints", ())
        excluded = excluded_vendors.intersection(hints)
        if excluded:
            recipe["itemVendorsHints"] = [pair for pair in hints if pair not in excluded]
            removed.update(excluded)
    if removed != excluded_vendors or vendor_pairs.intersection(excluded_vendors):
        raise ValueError("Excluded vendor evidence conflicts with confirmed or missing reference routes")
    counts["excluded vendor pairs"] = len(removed)

    for pending, confirmed, verified_pairs in (
        ("itemVendorsHints", "itemVendorsVerified", vendor_pairs),
        ("itemQuestsHints", "itemQuestsVerified", quest_pairs),
    ):
        used = set()
        for recipe in catalog.values():
            hints = recipe.get(pending, ())
            matched = [pair for pair in hints if pair in verified_pairs]
            if matched:
                recipe[confirmed] = matched
                recipe[pending] = [pair for pair in hints if pair not in verified_pairs]
                used.update(matched)
        if used != verified_pairs:
            raise ValueError(f"{confirmed} evidence has no matching reference route: {sorted(verified_pairs - used)}")
        counts[confirmed] = len(used)
    screenshot_vendors = defaultdict(set)
    for page in evidence.get("vendorScreenshots", ()):
        for price in page["prices"]:
            for item in price["items"]:
                screenshot_vendors[item].add(page["npcID"])
    used = set()
    for recipe in catalog.values():
        matches = {(item, npc) for item in recipe["teachingItems"] for npc in screenshot_vendors.get(item, ())}
        if matches:
            existing = set(recipe.get("itemVendorsVerified", ()))
            recipe["itemVendorsVerified"] = sorted(existing | matches)
            recipe["itemVendorsHints"] = [pair for pair in recipe.get("itemVendorsHints", ()) if pair not in matches]
            used.update(matches)
    screenshot_pairs = {(item, npc) for item, npcs in screenshot_vendors.items() for npc in npcs}
    if used != screenshot_pairs:
        raise ValueError(f"Screenshot evidence has no matching teaching item: {sorted(screenshot_pairs - used)}")
    if screenshot_pairs.intersection(excluded_vendors):
        raise ValueError("Excluded vendor evidence conflicts with a screenshot")
    counts["screenshot vendor pairs"] = len(used)
    return counts


def lua_table(values):
    return "{" + ",".join(lua_table(value) if isinstance(value, tuple) else str(value) for value in values) + "}"


def read_display_names(catalog, directories, display_path):
    display = json.loads(display_path.read_text(encoding="utf-8"))
    item_ids, vendor_ids = set(), set()
    for recipe in catalog.values():
        item_ids.update(recipe["products"] + recipe["teachingItems"])
        item_ids.update(item for item, _ in recipe["materials"])
        for item, npc, _, _, cost, _ in recipe["vendors"]:
            item_ids.update((item, cost))
            vendor_ids.add(npc)
        for field in ("itemVendorsVerified", "itemVendorsHints"):
            vendor_ids.update(npc for _, npc in recipe.get(field, ()))

    item_names = {}
    for locale, filename in enumerate(("ItemSparse.zhCN.csv", "ItemSparse.csv")):
        path = next((folder / filename for folder in directories if (folder / filename).is_file()), None)
        if path is None:
            raise ValueError(f"missing {filename} for {BUILD}")
        with path.open(encoding="utf-8-sig", newline="") as stream:
            for row in csv.DictReader(stream):
                item = int(row["ID"])
                if item in item_ids and row["Display_lang"]:
                    item_names.setdefault(item, ["", ""])[locale] = row["Display_lang"]
    references = {int(item): names for item, names in display["referenceItems"].items()
                  if int(item) in item_ids - item_names.keys()}
    vendors = {int(npc): names for npc, names in display["vendors"].items() if int(npc) in vendor_ids}
    print("Display names:", len(item_names), "items;", len(references), "item references;",
          len(item_ids - item_names.keys() - references.keys()), "items without names;",
          sum(any(row[i] for i in (0, 2)) and any(row[i] for i in (1, 3)) for row in vendors.values()),
          "vendors with name and map of", len(vendor_ids))
    return item_names, references, vendors


def write_catalog(path, catalog, hashes, df_folder, evidence, display_names):
    lines = [f"-- Generated by BuildForeverRecipeCatalog.py from WoW Forever {BUILD} DB2."]
    lines.append(f"-- {evidence.name} sha256 {hashlib.sha256(evidence.read_bytes()).hexdigest()}")
    for name in ("Data_ProfLearningSources.lua", "Data_ProfRecipes.lua"):
        lines.append(f"-- DF {name} sha256 {hashlib.sha256((df_folder / name).read_bytes()).hexdigest()}")
    for name, digest in hashes.items():
        lines.append(f"-- {name}.csv sha256 {digest}")
    lines += ["local Addon = _G.YiboCrafting", "Addon.RecipeCatalog = {"]
    for profession in PROFESSIONS:
        lines.append(f"    [{profession}] = {{")
        for (skill, spell), recipe in catalog.items():
            if skill != profession:
                continue
            fields = [f"{name}={lua_table(recipe[name])}" for name in ("products", "materials", "teachingItems", "vendors",
                                                             "trainerHints", "itemVendorsHints", "itemQuestsHints",
                                                             "itemVendorsVerified", "itemQuestsVerified")
                      if recipe.get(name)]
            if recipe.get("trainerVerified"):
                fields.append("trainerVerified=true")
            if recipe["productIcon"]:
                fields.append(f"productIcon={recipe['productIcon']}")
            if recipe["grantSkill"] is not None:
                fields.append(f"grantSkill={recipe['grantSkill']}")
            lines.append(f"        [{spell}] = {{" + ", ".join(fields) + "},")
        lines.append("    },")
    lines.append("}")
    for field, names in zip(("RecipeItemNames", "RecipeItemNameReferences", "RecipeVendorNames"), display_names):
        lines.append(f"Addon.{field} = {{")
        for entity, labels in sorted(names.items()):
            strings = ",".join(json.dumps(label, ensure_ascii=False) for label in labels)
            lines.append(f"    [{entity}]={{{strings}}},")
        lines.append("}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db2", type=Path, nargs="+", required=True, help=f"directories with CSV exports for {BUILD}")
    parser.add_argument("--df-data", type=Path, required=True, help="installed DungeonsForeverProf/Core/Data directory")
    parser.add_argument("--output", type=Path, default=Path("YiboCrafting/Forever/RecipeCatalog.lua"))
    args = parser.parse_args()
    tables, hashes = read_tables(args.db2)
    catalog = build_catalog(tables)
    print("Catalog recipes per profession:", dict(sorted(Counter(skill for skill, _ in catalog).items())))
    for field in ("products", "productIcon", "materials", "teachingItems", "vendors"):
        print(field, sum(bool(recipe[field]) for recipe in catalog.values()))
    print("grantSkill", sum(recipe["grantSkill"] is not None for recipe in catalog.values()))
    print("DF audit:", dict(audit_df(catalog, args.df_data)))
    evidence = Path(__file__).with_name("ForeverRecipeSourceEvidence.json")
    print("Cross-checked sources:", apply_source_evidence(catalog, evidence))
    display = Path(__file__).with_name("ForeverRecipeDisplayNames.json")
    names = read_display_names(catalog, args.db2, display)
    write_catalog(args.output, catalog, hashes, args.df_data, evidence, names)


if __name__ == "__main__":
    main()
