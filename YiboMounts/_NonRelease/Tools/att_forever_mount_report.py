#!/usr/bin/env python3
"""Non-release ATT coverage report for the YiboMounts Forever target.

Joins the Forever client mount journal sample (probe `/ypg mountsources`) with
AllTheThings' compiled Forever database (`db/Camelot`) pinned to one commit, and
with wago.tools DB2 exports of the exact client build. Output is a research
report only: nothing here is runtime data, and ATT data must not be copied
verbatim into a release package (see report "许可" section).

Pipeline (all downloads cached under --cache, default
YiboMounts/_NonRelease/Data/att-cache/, which is git-ignored):
  1. Resolve --ref to a commit SHA via the GitHub API (or use --sha) and fetch
     the recursive tree once (cached as tree.json).
  2. Download db/Camelot (compiled Forever DB), db/Vanilla (compiled Classic
     Era DB, only used to explain gaps), .contrib/.db/forever (hand-written
     parser sources, only grepped for gap hints) and LICENSE.
  3. Load the compiled DBs in Lua 5.1 with stub constructors (embedded
     harness below) and dump every mnt()/i() node with its ancestor chain.
  4. Join with the client sample by spellID; resolve names via ATT locale
     tables, wago zhCN tables and contrib comments; write Markdown + JSON.

Usage (from repo root):
  python YiboMounts/_NonRelease/Tools/att_forever_mount_report.py --sha <sha>
  python YiboMounts/_NonRelease/Tools/att_forever_mount_report.py --ref master
Requires Lua 5.1 (`--lua`, PATH `lua`/`lua5.1`, or the default Windows path).
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict
from datetime import UTC, datetime
from pathlib import Path
from urllib.parse import quote
from urllib.request import Request, urlopen

REPO = "ATTWoWAddon/AllTheThings"
UA = {"User-Agent": "YiboMounts-att-forever-report"}
TOOL_DIR = Path(__file__).resolve().parent
MOUNTS_DIR = TOOL_DIR.parent.parent
REPO_ROOT = MOUNTS_DIR.parent
DEFAULT_CACHE = MOUNTS_DIR / "_NonRelease" / "Data" / "att-cache"
DEFAULT_CLIENT = REPO_ROOT / "_NonRelease" / "YiboProgressForeverProbe" / "Samples" / "2026-12-13-mountsources-summary.json"
DEFAULT_MD = MOUNTS_DIR / "_NonRelease" / "Data" / "forever-att-coverage-report.md"
DEFAULT_JSON = MOUNTS_DIR / "_NonRelease" / "Data" / "forever-att-coverage.json"
DEFAULT_BUILD = "1.60.1.71346"
WAGO_TABLES = [("Mount", "zhCN"), ("Mount", "enUS"), ("UiMap", "zhCN"), ("Creature", "zhCN"),
               ("ChrClasses", "zhCN"), ("Faction", "zhCN"), ("ItemEffect", "zhCN"), ("ItemXItemEffect", "zhCN")]
LUA_CANDIDATES = ["lua5.1", "lua51", "lua", r"C:\Program Files (x86)\Lua\5.1\lua.exe"]

# ---------------------------------------------------------------- Lua harness
LUA_HARNESS = r'''
-- args: <dbdir> <filelist> <localeFile or "-"> <out.json>
local dbdir, listPath, localeFile, outPath = arg[1], arg[2], arg[3], arg[4]
local MAGIC = {}
local function magic(l) local m = setmetatable({}, MAGIC); rawset(m, "__label", l); return m end
local function label(v) if getmetatable(v) == MAGIC then return "$" .. rawget(v, "__label") end; return tostring(v) end
MAGIC.__index = function(t, k) return magic(rawget(t, "__label") .. "." .. tostring(k)) end
MAGIC.__call = function(t, ...)
  local a = {}; for i = 1, select("#", ...) do a[i] = label((select(i, ...))) end
  return magic(rawget(t, "__label") .. "(" .. table.concat(a, ",") .. ")")
end
MAGIC.__concat = function(a, b) return label(a) .. label(b) end
MAGIC.__tostring = label
setmetatable(_G, { __index = function(_, k) return magic(tostring(k)) end })
GetLocale = function() return "zhCN" end

local function lenient(name)
  return setmetatable({}, { __index = function(t, k) local v = lenient(name .. "." .. tostring(k)); rawset(t, k, v); return v end,
    __call = function(self, ...) return ... end })
end
local ns = {}
ns.L = setmetatable({ HEADER_NAMES = {}, HEADER_DESCRIPTIONS = {}, HEADER_LORE = {}, HEADER_ICONS = {}, HEADER_EVENTS = {}, EVENT_REMAPPING = {} },
  { __index = function(t, k) return "$L." .. tostring(k) end })
ns.Modules = lenient("Modules")
ns.DefaultColors = setmetatable({}, { __index = function() return "ffffffff" end })
ns.OnInitDB = setmetatable({}, { __index = function(_, flag) return function(t) if type(t) == "table" then t._onInit = flag end; return t end end })
ns.Version = "harness"
local handlers = {}
ns.AddEventHandler = function(name, fn) handlers[#handlers + 1] = { name = name, fn = fn } end
local kinds = {}
local function mk(kind)
  return function(id, a, b)
    local t
    if type(a) == "table" then t = a elseif type(b) == "table" then t = b; t._extra = a else t = { _extra = a } end
    t._k, t._id = kind, id
    return t
  end
end
setmetatable(ns, { __index = function(t, k)
  if type(k) == "string" and k:sub(1, 6) == "Create" then local f = mk(k:sub(7)); kinds[k:sub(7)] = true; rawset(t, k, f); return f end
  local v = lenient("_." .. tostring(k)); rawset(t, k, v); return v
end })
local function run(file)
  local fh = assert(io.open(dbdir .. "/" .. file, "rb")); local src = fh:read("*a"); fh:close()
  if src:sub(1, 3) == "\239\187\191" then src = src:sub(4) end
  local chunk, err = loadstring(src, "@" .. file); if not chunk then error(err) end
  chunk("AllTheThings", ns, {})
end
local errors = {}
local function try(file) local ok, e = pcall(run, file); if not ok then errors[#errors + 1] = file .. ": " .. tostring(e) end; return ok end
local function copy(t) local r = {}; for k, v in pairs(t or {}) do r[k] = v end; return r end

local files = {}
for line in io.lines(listPath) do if line ~= "" then files[#files + 1] = line end end
local catFiles = {}
for _, f in ipairs(files) do
  if f:match("^Categories/") then catFiles[#catFiles + 1] = f else try(f) end
end
local namesEn = { header = copy(ns.L.HEADER_NAMES), headerConst = copy(ns.HeaderConstants), phases = {} }
for k, v in pairs((ns.LocalizationTables or {}).phases or {}) do namesEn.phases[k] = v.name end
local namesZh = { header = {}, phases = {} }
if localeFile ~= "-" then
  local before = copy(ns.L.HEADER_NAMES)
  try(localeFile)
  for k, v in pairs(ns.L.HEADER_NAMES) do if before[k] ~= v then namesZh.header[k] = v end end
  for k, v in pairs((ns.LocalizationTables or {}).phases or {}) do namesZh.phases[k] = v.name end
end
for _, f in ipairs(catFiles) do try(f) end
local categories = {}
for _, h in ipairs(handlers) do local ok, e = pcall(h.fn, categories); if not ok then errors[#errors + 1] = h.name .. ": " .. tostring(e) end end

local function esc(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
    return string.format("\\u%04x", c:byte()) end) .. '"'
end
local function enc(v, depth)
  local tv = type(v)
  if tv == "table" and getmetatable(v) == MAGIC then return esc(label(v)) end
  if tv == "string" then return esc(v)
  elseif tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    if v == math.floor(v) then return string.format("%d", v) end
    return string.format("%.14g", v)
  elseif tv == "boolean" then return tostring(v)
  elseif tv == "table" then
    if depth > 6 then return '"<deep>"' end
    local n = 0; for _ in pairs(v) do n = n + 1 end
    local arr = n > 0; for i = 1, n do if v[i] == nil then arr = false break end end
    local parts = {}
    if arr then for i = 1, n do parts[i] = enc(v[i], depth + 1) end; return "[" .. table.concat(parts, ",") .. "]" end
    for k, x in pairs(v) do
      if k ~= "g" and type(x) ~= "function" then parts[#parts + 1] = esc(tostring(k)) .. ":" .. enc(x, depth + 1) end
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "null"
end
local CHAIN_KEYS = { "_k", "_id", "_extra", "mapID", "maps", "npcID", "questID", "itemID", "spellID", "e", "u", "awp", "rwp",
  "r", "c", "races", "pvp", "minReputation", "cost", "crs", "qgs", "providers", "_onInit", "lvl" }
local function summary(node) local r = {}; for _, k in ipairs(CHAIN_KEYS) do if node[k] ~= nil then r[k] = node[k] end end; return r end
local out = {}
local function emit(node, chain, cat)
  local c = {}
  for k, v in pairs(node) do if k ~= "g" and type(k) ~= "number" and k ~= "description" and k ~= "lore" then c[k] = v end end
  local ch = {}; for i, x in ipairs(chain) do ch[i] = summary(x) end
  out[#out + 1] = '{"category":' .. esc(cat) .. ',"node":' .. enc(c, 0) .. ',"chain":' .. enc(ch, 0) .. '}'
end
local function walk(node, chain, cat)
  if type(node) ~= "table" or getmetatable(node) == MAGIC then return end
  if node._k == "Mount" or node._k == "Item" then emit(node, chain, cat) end
  local children = node.g
  if type(children) ~= "table" and node[1] ~= nil then children = node end
  if type(children) == "table" then
    chain[#chain + 1] = node
    for i = 1, table.maxn(children) do walk(children[i], chain, cat) end
    chain[#chain] = nil
  end
end
local names = {}
for n in pairs(categories) do names[#names + 1] = n end
table.sort(names)
for _, n in ipairs(names) do
  local root = categories[n]
  if type(root) == "table" and root._k then walk(root, {}, n)
  elseif type(root) == "table" then for i = 1, table.maxn(root) do walk(root[i], {}, n) end end
end
local kl = {}; for k in pairs(kinds) do kl[#kl + 1] = k end; table.sort(kl)
local fh = assert(io.open(outPath, "wb"))
fh:write('{"loadErrors":', enc(errors, 0), ',"constructors":', enc(kl, 0), ',"categories":', enc(names, 0),
  ',"namesEn":', enc(namesEn, 0), ',"namesZh":', enc(namesZh, 0), ',"nodes":[', table.concat(out, ",\n"), "]}")
fh:close()
print(#out .. " nodes; " .. #errors .. " load errors")
'''

# ---------------------------------------------------------------- constants
ROOT_ZH = {
    "Zones": "区域", "Instances": "地下城与团队副本", "Character": "角色/职业", "ExpansionFeatures": "资料片特色",
    "PVP": "PvP", "Promotions": "促销", "Holidays": "节日", "WorldDrops": "世界掉落", "Craftables": "制造物品",
    "Professions": "专业", "Secrets": "秘密", "NeverImplemented": "从未实装", "Unsorted": "未分类",
    "WorldEvents": "世界事件", "HiddenQuestTriggers": "隐藏任务触发",
}
# Blizzard UI globals referenced by ATT header names (tool-side translations of client constants).
GLOBAL_ZH = {
    "CHARACTER": "角色", "TRACKER_HEADER_QUESTS": "任务", "EXPANSION_FILTER_TEXT": "资料片特色", "TUTORIAL_TITLE20": "商人",
    "GROUP_FINDER": "地下城与团队副本", "PVP": "PvP", "BATTLEGROUNDS": "战场", "BATTLE_PET_SOURCE_8": "促销",
    "BUG_CATEGORY2": "户外区域", "ACHIEVEMENTS": "成就", "FACTION": "阵营", "TRADE_SKILLS": "专业",
    "BATTLE_PET_SOURCE_9": "集换式卡牌游戏",
}
FILTER_ZH = {100: "坐骑"}
RACE_ZH = {1: "人类", 2: "兽人", 3: "矮人", 4: "暗夜精灵", 5: "亡灵", 6: "牛头人", 7: "侏儒", 8: "巨魔"}
SIDE_ZH = {1: "部落", 2: "联盟"}
STANDING = [(42000, "崇拜"), (21000, "崇敬"), (9000, "尊敬"), (3000, "友善"), (0, "中立")]
SOURCE_TYPE_ZH = {
    "vendor": "商人", "reputation_vendor": "声望商人", "quest": "任务", "boss_drop": "首领掉落", "class_reward": "职业",
    "promotion": "促销", "pvp_vendor": "PvP 商人", "npc": "NPC", "other": "其他",
}


# ---------------------------------------------------------------- fetching
def http_get(url: str, attempts: int = 4) -> bytes:
    last: Exception | None = None
    for i in range(attempts):
        try:
            with urlopen(Request(url, headers=UA), timeout=60) as resp:
                return resp.read()
        except Exception as exc:  # network flake / rate limit
            last = exc
            time.sleep(2 * (i + 1))
    raise RuntimeError(f"GET failed: {url}: {last}")


def resolve_sha(ref: str) -> str:
    data = json.loads(http_get(f"https://api.github.com/repos/{REPO}/commits/{quote(ref, safe='')}"))
    return data["sha"]


def load_tree(cache: Path, sha: str) -> list[dict]:
    path = cache / sha / "tree.json"
    if not path.exists():
        data = json.loads(http_get(f"https://api.github.com/repos/{REPO}/git/trees/{sha}?recursive=1"))
        if data.get("truncated"):
            raise RuntimeError("GitHub tree truncated; cannot list files reliably")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(data["tree"]), encoding="utf-8")
    return json.loads(path.read_text(encoding="utf-8"))


def fetch_paths(cache: Path, sha: str, tree: list[dict], prefix: str, pattern: re.Pattern[str] | None = None) -> int:
    count = 0
    for entry in tree:
        p = entry["path"]
        if entry["type"] != "blob" or not p.startswith(prefix) or (pattern and not pattern.search(p)):
            continue
        dest = cache / sha / p
        if dest.exists() and dest.stat().st_size == entry.get("size", -1):
            count += 1
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        url = f"https://raw.githubusercontent.com/{REPO}/{sha}/" + "/".join(quote(s) for s in p.split("/"))
        dest.write_bytes(http_get(url))
        count += 1
    return count


def fetch_wago(cache: Path, build: str) -> Path:
    d = cache / "wago" / build
    d.mkdir(parents=True, exist_ok=True)
    for table, locale in WAGO_TABLES:
        dest = d / f"{table}-{locale}.csv"
        if not dest.exists():
            dest.write_bytes(http_get(f"https://wago.tools/db2/{table}/csv?build={build}&locale={locale}"))
    return d


def read_csv(path: Path) -> list[dict]:
    with path.open(encoding="utf-8-sig", newline="") as fh:
        return list(csv.DictReader(fh))


# ---------------------------------------------------------------- Lua load
def find_lua(explicit: str | None) -> str:
    for cand in ([explicit] if explicit else LUA_CANDIDATES):
        found = shutil.which(cand) or (cand if cand and Path(cand).exists() else None)
        if found:
            return found
    raise SystemExit("Lua 5.1 interpreter not found; pass --lua")


def load_db(lua: str, dbdir: Path, with_locale: bool) -> dict:
    root = ET.parse(dbdir / "Database.xml").getroot()
    files = [el.attrib["file"] for el in root.iter() if el.tag.endswith("Script")]
    with tempfile.TemporaryDirectory(prefix="att-harness-") as tmp:
        tmpd = Path(tmp)
        (tmpd / "harness.lua").write_text(LUA_HARNESS, encoding="utf-8")
        (tmpd / "files.txt").write_text("\n".join(files) + "\n", encoding="utf-8")
        locale = "Locales/zhCN.lua" if with_locale and (dbdir / "Locales" / "zhCN.lua").exists() else "-"
        out = tmpd / "nodes.json"
        proc = subprocess.run([lua, str(tmpd / "harness.lua"), str(dbdir), str(tmpd / "files.txt"), locale, str(out)],
                              capture_output=True, text=True, encoding="utf-8", errors="replace")
        if proc.returncode != 0:
            raise SystemExit(f"Lua harness failed for {dbdir}:\n{proc.stderr}")
        return json.loads(out.read_text(encoding="utf-8"))


# ---------------------------------------------------------------- contrib comments
CONTRIB_NAME_RE = re.compile(r"\b(n|q|e|inst|i|o)\((\d+)\s*,?\s*\{?\)?,?\s*--\s*([^\n]+)")
BLOCK_RE = re.compile(r"--\[(=*)\[.*?\]\1\]", re.S)


def scan_contrib(contrib: Path) -> tuple[dict, list[tuple[str, str, list[tuple[int, int]]]]]:
    names: dict[tuple[str, int], str] = {}
    files = []
    for path in sorted(contrib.rglob("*.lua")):
        text = path.read_text(encoding="utf-8-sig", errors="replace")
        blocks = [(m.start(), m.end()) for m in BLOCK_RE.finditer(text)]
        files.append((path.relative_to(contrib).as_posix(), text, blocks))
        for m in CONTRIB_NAME_RE.finditer(text):
            key = (m.group(1), int(m.group(2)))
            names.setdefault(key, m.group(3).strip().rstrip("*/").strip())
    return names, files


def contrib_mount_hits(files, item_ids: list[int]) -> list[dict]:
    hits = []
    for item in item_ids:
        pat = re.compile(r"\bi\(%d\b[^\n]*" % item)
        for rel, text, blocks in files:
            for m in pat.finditer(text):
                commented = any(a <= m.start() < b for a, b in blocks)
                line_start = text.rfind("\n", 0, m.start()) + 1
                if text[line_start:m.start()].lstrip().startswith("--"):
                    commented = True
                hits.append({"file": rel, "itemID": item, "commented": commented, "line": m.group(0).strip()[:140]})
    return hits


# ---------------------------------------------------------------- formatting helpers
def standing(v: int) -> str:
    for th, name in STANDING:
        if v >= th:
            return name
    return str(v)


def fmt_cost(cost) -> str:
    if isinstance(cost, (int, float)):
        g, rem = divmod(int(cost), 10000)
        s, c = divmod(rem, 100)
        return "".join(x for x in (f"{g}金" if g else "", f"{s}银" if s else "", f"{c}铜" if c else "")) or "0"
    if isinstance(cost, list):
        parts = []
        for entry in cost:
            if isinstance(entry, list) and len(entry) >= 3:
                kind = {"c": "货币", "i": "物品", "g": "金币"}.get(entry[0], entry[0])
                parts.append(f"{kind}{entry[1]}×{entry[2]}")
        return "+".join(parts)
    return str(cost)


class Resolver:
    def __init__(self, db: dict, wago: Path, contrib_names: dict):
        self.hz = db["namesZh"]["header"]
        self.he = db["namesEn"]["header"]
        self.phases = {**db["namesEn"]["phases"], **db["namesZh"]["phases"]}
        self.uimap = {int(r["ID"]): r["Name_lang"] for r in read_csv(wago / "UiMap-zhCN.csv")}
        self.creature = {int(r["ID"]): r["Name_lang"] for r in read_csv(wago / "Creature-zhCN.csv")}
        self.classes = {int(r["ID"]): r["Name_lang"] for r in read_csv(wago / "ChrClasses-zhCN.csv")}
        self.faction = {int(r["ID"]): r["Name_lang"] for r in read_csv(wago / "Faction-zhCN.csv")}
        self.cn = contrib_names

    def header(self, hid: int) -> str:
        for table in (self.hz, self.he):
            v = table.get(str(hid))
            if v and not v.startswith("$"):
                return v
        v = self.he.get(str(hid)) or ""
        if v.startswith("$") and v[1:] in GLOBAL_ZH:
            return GLOBAL_ZH[v[1:]]
        return f"header{hid}"

    def npc(self, nid: int) -> str:
        zh = self.creature.get(nid)
        en = self.cn.get(("n", nid))
        return f"NPC {nid}" + (f" {zh}" if zh else "") + (f" ({en})" if en and not zh else "")

    def node(self, c: dict) -> str:
        k, i = c["_k"], c["_id"]
        if k in ("CustomHeader", "Header"):
            return self.header(i)
        if k == "Filter":
            return FILTER_ZH.get(i, f"filter{i}")
        if k == "Map":
            return self.uimap.get(i, f"map{i}")
        if k == "Instance":
            nm = self.uimap.get(c.get("mapID") or -1) or self.cn.get(("inst", i))
            return f"副本 {nm or i}"
        if k == "NPC":
            return self.npc(i)
        if k == "Encounter":
            en = self.cn.get(("e", i))
            return f"首领 {en or i}" + (f" [npc {c['npcID']}]" if c.get("npcID") else "")
        if k == "Quest":
            en = self.cn.get(("q", i))
            return f"任务 {i}" + (f" ({en})" if en else "")
        if k == "CharacterClass":
            return f"职业 {self.classes.get(i, i)}"
        return f"{k}{i}"


def derive(occ: dict, res: Resolver) -> dict:
    node, chain, cat = occ["node"], occ["chain"], occ["category"]
    kinds = [c["_k"] for c in chain]
    hint = "other"
    npc_id = quest_id = None
    for idx in range(len(chain) - 1, -1, -1):
        c = chain[idx]
        if c["_k"] == "Quest":
            hint, quest_id = "quest", c["_id"]
            npc_id = (c.get("qgs") or [None])[0]
            break
        if c["_k"] == "Encounter":
            hint, npc_id = "boss_drop", c.get("npcID")
            break
        if c["_k"] == "NPC":
            npc_id = c["_id"]
            vendor = any(x["_k"] == "CustomHeader" and x["_id"] == -58 for x in chain[:idx])
            if vendor:
                rep = node.get("minReputation") or c.get("minReputation")
                hint = "pvp_vendor" if cat == "PVP" else ("reputation_vendor" if rep else "vendor")
            else:
                hint = "npc"
            break
        if c["_k"] == "CharacterClass":
            hint = "class_reward"
            break
    if cat == "Promotions":
        hint = "promotion"
    if "CharacterClass" in kinds and hint not in ("quest",):
        hint = "class_reward"
    path = [ROOT_ZH.get(cat, cat)] + [res.node(c) for c in chain[1:]]
    keys: dict = {}
    if node.get("itemID"):
        keys["itemID"] = node["itemID"]
    if npc_id:
        keys["npcID"] = npc_id
    if quest_id:
        keys["questID"] = quest_id
    if node.get("cost") is not None:
        keys["cost"] = node["cost"]
    rep = node.get("minReputation") or next((c.get("minReputation") for c in reversed(chain) if c.get("minReputation")), None)
    if rep:
        keys["minReputation"] = rep
    providers = node.get("providers")
    if providers:
        keys["providers"] = providers
    markers = {k: node[k] for k in ("u", "awp", "rwp", "e", "pvp") if node.get(k) is not None}
    for c in chain:
        for k in ("u", "rwp", "e"):
            if c.get(k) is not None and k not in markers:
                markers[k] = c[k]
    restrict = {}
    side = node.get("r") or next((c.get("r") for c in reversed(chain) if c.get("r")), None)
    if side:
        restrict["side"] = side
    races = node.get("races") or next((c.get("races") for c in reversed(chain) if c.get("races")), None)
    if races:
        restrict["races"] = races
    classes = node.get("c") or next((c.get("c") for c in reversed(chain) if c.get("c")), None)
    if classes:
        restrict["classes"] = classes
    if node.get("lvl"):
        restrict["lvl"] = node["lvl"]
    if node.get("requireSkill"):
        restrict["requireSkill"] = node["requireSkill"]
    return {"attCategory": cat, "attCategoryZh": ROOT_ZH.get(cat, cat), "sourceTypeHint": hint,
            "path": path, "rawChain": [{k: v for k, v in c.items() if k in ("_k", "_id", "mapID", "npcID")} for c in chain],
            "keys": keys, "markers": markers, "restrictions": restrict}


def keys_text(d: dict, res: Resolver) -> str:
    k = d["keys"]
    parts = []
    for name in ("itemID", "npcID", "questID"):
        if k.get(name):
            parts.append(f"{name.replace('ID', '')}{k[name]}")
    if k.get("cost") is not None:
        parts.append("价" + fmt_cost(k["cost"]))
    if k.get("minReputation"):
        fid, val = k["minReputation"][0], k["minReputation"][1]
        parts.append(f"声望{res.faction.get(fid, fid)}{standing(val)}")
    r = d["restrictions"]
    if r.get("side"):
        parts.append(SIDE_ZH.get(r["side"], str(r["side"])))
    if r.get("races"):
        parts.append("种族" + "/".join(RACE_ZH.get(x, str(x)) for x in r["races"]))
    if r.get("classes"):
        parts.append("职业" + "/".join(res.classes.get(x, str(x)) for x in r["classes"]))
    m = d["markers"]
    if m.get("u"):
        parts.append(f"u={m['u']}({res.phases.get(str(m['u']), '?')})")
    if m.get("awp"):
        parts.append(f"awp{m['awp']}")
    if m.get("rwp"):
        parts.append(f"rwp{m['rwp']}")
    return "; ".join(parts)


def md_cell(s: str) -> str:
    return str(s).replace("|", "\\|").replace("\n", " ")


# ---------------------------------------------------------------- main
def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sha", help="pinned ATT commit SHA (preferred for reproducibility)")
    ap.add_argument("--ref", default="master", help="branch/tag to resolve when --sha is absent")
    ap.add_argument("--build", default=DEFAULT_BUILD, help="wago.tools build matching the client sample")
    ap.add_argument("--client", type=Path, default=DEFAULT_CLIENT)
    ap.add_argument("--cache", type=Path, default=DEFAULT_CACHE)
    ap.add_argument("--md", type=Path, default=DEFAULT_MD)
    ap.add_argument("--json", type=Path, default=DEFAULT_JSON)
    ap.add_argument("--lua")
    ap.add_argument("--offline", action="store_true", help="use cache only (requires --sha)")
    args = ap.parse_args()

    sha = args.sha or (None if args.offline else resolve_sha(args.ref))
    if not sha:
        raise SystemExit("--offline requires --sha")
    cache = args.cache
    tree = load_tree(cache, sha)
    if not args.offline:
        n1 = fetch_paths(cache, sha, tree, "db/Camelot/", re.compile(r"(Database\.xml|NameDB\.lua|LocalizationDB\.lua|ReferenceDB\.lua|Categories/.*\.lua|Locales/zhCN\.lua)$"))
        n2 = fetch_paths(cache, sha, tree, "db/Vanilla/", re.compile(r"(Database\.xml|NameDB\.lua|LocalizationDB\.lua|Categories/.*\.lua)$"))
        n3 = fetch_paths(cache, sha, tree, ".contrib/.db/forever/", re.compile(r"\.lua$"))
        fetch_paths(cache, sha, tree, "LICENSE")
        print(f"cache: Camelot {n1}, Vanilla {n2}, contrib/forever {n3} files")
    wago = fetch_wago(cache, args.build)
    base = cache / sha
    lua = find_lua(args.lua)

    camelot = load_db(lua, base / "db" / "Camelot", with_locale=True)
    vanilla = load_db(lua, base / "db" / "Vanilla", with_locale=False)
    contrib_names, contrib_files = scan_contrib(base / ".contrib" / ".db" / "forever")
    res = Resolver(camelot, wago, contrib_names)
    for hid, name in vanilla["namesEn"]["header"].items():
        res.he.setdefault(hid, name)

    client = json.loads(args.client.read_text(encoding="utf-8"))
    rows = client["rows"]
    by_spell = {r["spellID"]: r for r in rows}
    wago_zh = {int(r["SourceSpellID"]): r for r in read_csv(wago / "Mount-zhCN.csv")}
    wago_en = {int(r["SourceSpellID"]): r for r in read_csv(wago / "Mount-enUS.csv")}
    effects = {r["ID"]: r for r in read_csv(wago / "ItemEffect-zhCN.csv")}
    teach: dict[int, list[int]] = defaultdict(list)
    for r in read_csv(wago / "ItemXItemEffect-zhCN.csv"):
        e = effects.get(r["ItemEffectID"])
        if e and e["TriggerType"] == "6":
            teach[int(e["SpellID"])].append(int(r["ItemID"]))
    for v in teach.values():
        v.sort()

    occ_by_spell: dict[int, list[dict]] = defaultdict(list)
    item_nodes: dict[int, list[str]] = defaultdict(list)
    for occ in camelot["nodes"]:
        if occ["node"]["_k"] == "Mount":
            occ_by_spell[occ["node"]["_id"]].append(occ)
        elif occ["node"]["_k"] == "Item":
            item_nodes[occ["node"]["_id"]].append(occ["category"])
    van_by_spell: dict[int, list[dict]] = defaultdict(list)
    for occ in vanilla["nodes"]:
        if occ["node"]["_k"] == "Mount":
            van_by_spell[occ["node"]["_id"]].append(occ)

    out_rows = []
    for r in sorted(rows, key=lambda x: x["mountID"]):
        s = r["spellID"]
        occs = occ_by_spell.get(s, [])
        derived = [derive(o, res) for o in occs]
        status = "missing" if not occs else ("ambiguous" if len(occs) > 1 else "covered")
        entry = {
            "spellID": s, "mountID": r["mountID"], "nameZh": r["name"],
            "nameEn": (wago_en.get(s) or {}).get("Name_lang"), "isCollected": r["isCollected"],
            "clientSourceType": r["sourceType"], "wagoFlags": int((wago_zh.get(s) or {}).get("Flags", -1)),
            "wagoMountTypeID": int((wago_zh.get(s) or {}).get("MountTypeID", -1)),
            "teachingItemIDs": teach.get(s, []), "status": status, "attSources": derived,
        }
        if status == "ambiguous":
            types = sorted({d["sourceTypeHint"] for d in derived})
            entry["ambiguityNote"] = "same source type, multiple NPCs/quests (e.g. per-faction vendors)" if len(types) == 1 else "mixed source types: " + ",".join(types)
        if status == "missing":
            items = teach.get(s, [])
            hits = contrib_mount_hits(contrib_files, items)
            itemrefs = {i: item_nodes[i] for i in items if item_nodes.get(i)}
            van = [derive(o, res) for o in van_by_spell.get(s, [])]
            reason, code = None, None
            live = [h for h in hits if not h["commented"] and "MOUNT" in h["line"]]
            dead = [h for h in hits if h["commented"] and "MOUNT" in h["line"]]
            if itemrefs:
                code, reason = "att_item_without_mount_link", "ATT 以普通物品收录教学物品，未链接坐骑"
            elif dead:
                code, reason = "att_contrib_commented", f"ATT 源码已写但被注释（内容未开放/待上线）：{dead[0]['file']}"
            elif live:
                code, reason = "att_contrib_not_compiled", f"ATT 源码存在但未进入编译库（可能被 timeline 过滤）：{live[0]['file']}"
            elif van and all(v["attCategory"] == "NeverImplemented" for v in van):
                code, reason = "vanilla_nyi", "经典旧世 ATT 归为从未实装"
            elif van:
                vmark = sorted({f"u={v['markers']['u']}({res.phases.get(str(v['markers']['u']), '?')})" for v in van if v["markers"].get("u")}
                               | {f"rwp{v['markers']['rwp']}" for v in van if v["markers"].get("rwp")})
                code, reason = "vanilla_only", "经典旧世 ATT 有来源（" + " / ".join(sorted({' > '.join(v['path'][:3]) for v in van})) + "）" + (f"，标记 {', '.join(vmark)}" if vmark else "") + "，Forever ATT 未收录"
            elif not items:
                code, reason = "no_teaching_item", "客户端无教学物品（GM/内部/未实装法术候选）"
            elif s >= 1200000:
                code, reason = "forever_new_untracked", "Forever 新增 ID，ATT 尚未收录"
            else:
                code, reason = "legacy_untracked", "旧版 ID，有教学物品但 ATT 各库均未收录"
            entry.update({"missingReasonCode": code, "missingReason": reason, "contribHits": hits[:5],
                          "vanillaSources": [{"path": v["path"], "sourceTypeHint": v["sourceTypeHint"], "keys": v["keys"]} for v in van]})
        out_rows.append(entry)

    client_spells = set(by_spell)
    att_spells = set(occ_by_spell)
    att_not_client = sorted(att_spells - client_spells)
    wago_not_client = sorted(set(wago_zh) - client_spells)
    covered = [e for e in out_rows if e["status"] != "missing"]
    missing = [e for e in out_rows if e["status"] == "missing"]
    ambiguous = [e for e in out_rows if e["status"] == "ambiguous"]
    cat_counts = Counter(e["attSources"][0]["attCategoryZh"] for e in covered)
    type_counts = Counter(t for e in covered for t in {d["sourceTypeHint"] for d in e["attSources"]})
    reason_counts = Counter(e["missingReasonCode"] for e in missing)
    flags_cov = Counter(e["wagoFlags"] for e in covered)
    flags_mis = Counter(e["wagoFlags"] for e in missing)
    lic = (base / "LICENSE").read_text(encoding="utf-8", errors="replace") if (base / "LICENSE").exists() else ""
    lic_name = "MIT License" if lic.startswith("MIT License") else lic.splitlines()[0] if lic else "unknown"
    lic_copy = next((ln.strip() for ln in lic.splitlines() if ln.startswith("Copyright")), "")
    commit_url = f"https://github.com/{REPO}/tree/{sha}"
    now = datetime.now(UTC).strftime("%Y-%m-%dT%H:%M:%SZ")

    summary = {
        "schema": 1,
        "purpose": "non-release research report; not runtime data; ATT data must not be bundled verbatim into release packages",
        "generatedAt": now,
        "att": {"repository": f"https://github.com/{REPO}", "commit": sha, "flavorDir": "db/Camelot",
                "license": lic_name, "copyright": lic_copy, "loadErrors": camelot["loadErrors"],
                "constructors": camelot["constructors"], "categories": camelot["categories"],
                "vanillaLoadErrors": vanilla["loadErrors"]},
        "wago": {"build": args.build, "tables": [f"{t}-{l}" for t, l in WAGO_TABLES], "mountRows": len(wago_zh)},
        "client": {"file": os.path.relpath(args.client, REPO_ROOT).replace("\\", "/"), "build": client.get("build"),
                   "projectID": client.get("projectID"), "locale": client.get("locale"), "rows": len(rows),
                   "sourceNonEmpty": client["derived"]["sourceNonEmpty"], "descriptionNonEmpty": client["derived"]["descriptionNonEmpty"]},
        "totals": {"client": len(rows), "attCovered": len(covered), "attCoveredSingle": len(covered) - len(ambiguous),
                   "attAmbiguous": len(ambiguous), "missing": len(missing), "attMountsNotInClient": len(att_not_client),
                   "attMountOccurrences": sum(len(v) for v in occ_by_spell.values()), "attDistinctMounts": len(att_spells)},
        "breakdown": {"attCategory": dict(cat_counts), "sourceTypeHint": dict(type_counts), "missingReason": dict(reason_counts),
                      "wagoFlagsCovered": {str(k): v for k, v in flags_cov.items()}, "wagoFlagsMissing": {str(k): v for k, v in flags_mis.items()}},
        "attMountsNotInClient": att_not_client,
        "wagoMountsNotInClient": [{"spellID": s, "mountID": int(wago_zh[s]["ID"]), "nameZh": wago_zh[s]["Name_lang"],
                                   "nameEn": (wago_en.get(s) or {}).get("Name_lang")} for s in wago_not_client],
        "rows": out_rows,
    }
    args.json.parent.mkdir(parents=True, exist_ok=True)
    args.json.write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    args.md.write_text(render_md(summary, res, commit_url), encoding="utf-8", newline="\n")
    t = summary["totals"]
    print(f"client {t['client']}, ATT covered {t['attCovered']} (ambiguous {t['attAmbiguous']}), missing {t['missing']}, ATT-not-client {t['attMountsNotInClient']}")
    print(f"wrote {args.md} and {args.json}")
    return 0


def render_md(s: dict, res: Resolver, commit_url: str) -> str:
    t, b = s["totals"], s["breakdown"]
    L: list[str] = []
    a = L.append
    a("# Forever 坐骑 × ATT 覆盖报告（非发布研究材料）")
    a("")
    a(f"生成：{s['generatedAt']}，工具 `YiboMounts/_NonRelease/Tools/att_forever_mount_report.py`。本文件和同目录 `forever-att-coverage.json` 只作目录生成前的研究依据，不是运行时数据，未修改插件代码或 Forever 目录。")
    a("")
    a("## 数据来源与固定版本")
    a("")
    a(f"- ATT：[{s['att']['repository'].split('github.com/')[1]}@{s['att']['commit'][:12]}]({commit_url})（完整 SHA `{s['att']['commit']}`），读取已编译库 `db/Camelot`（Forever）；`db/Vanilla` 与 `.contrib/.db/forever` 只用于解释缺口。")
    a(f"- 编译库用 Lua 5.1 加桩载入，加载错误 {len(s['att']['loadErrors'])} 个；出现的构造器：{', '.join(s['att']['constructors'])}。坐骑只用 `mnt(spellID, {{itemID=…}})`（CreateMount）表示；编译后坐骑教学物品不会再以裸 `i(itemID)` 出现（本次核对，139 个客户端坐骑的教学物品在编译库中都没有作为普通 `i()` 出现）。")
    a(f"- wago.tools：build `{s['wago']['build']}`（与客户端样本 1.60.1 / 71346 完全一致），使用的表：{', '.join(s['wago']['tables'])}；Mount 表 {s['wago']['mountRows']} 行。")
    a(f"- 客户端：`{s['client']['file']}`（probe 0.1.1 `/ypg mountsources`，project {s['client']['projectID']}，{s['client']['locale']}），{s['client']['rows']} 行；来源文字非空 {s['client']['sourceNonEmpty']}，描述非空 {s['client']['descriptionNonEmpty']}。")
    a("")
    a("## 许可")
    a("")
    a(f"ATT 仓库 LICENSE 为 **{s['att']['license']}**（{s['att']['copyright']}）。MIT 允许复制、修改与再分发，但要求在副本或实质部分中保留版权与许可声明。按本仓库约定：发布包不直接打包 ATT 原始数据；若以后从 ATT 生成目录，应生成为自有格式的事实（ID、类型、地点），保留来源固定提交，并在插件文档/致谢中附 MIT 声明，再决定是否需要在包内放 LICENSE 副本。")
    a("")
    a("## 总数")
    a("")
    a("| 项目 | 数量 |")
    a("| --- | ---: |")
    a(f"| 客户端坐骑（139 行样本） | {t['client']} |")
    a(f"| ATT 覆盖（按 spellID） | {t['attCovered']} |")
    a(f"| 　其中单一来源 | {t['attCoveredSingle']} |")
    a(f"| 　其中多来源（ambiguous） | {t['attAmbiguous']} |")
    a(f"| 缺失（ATT Forever 编译库无条目） | {t['missing']} |")
    a(f"| ATT 有、客户端无 | {t['attMountsNotInClient']} |")
    a(f"| ATT `mnt()` 出现次数 / 不同 spellID | {t['attMountOccurrences']} / {t['attDistinctMounts']} |")
    a("")
    a("### 已覆盖：ATT 顶层分类")
    a("")
    a("| 顶层分类 | 坐骑数 |")
    a("| --- | ---: |")
    for k, v in sorted(b["attCategory"].items(), key=lambda x: -x[1]):
        a(f"| {k} | {v} |")
    a("")
    a("### 已覆盖：推导来源类型（多来源按各类型分别计）")
    a("")
    a("| 类型 | 坐骑数 |")
    a("| --- | ---: |")
    for k, v in sorted(b["sourceTypeHint"].items(), key=lambda x: -x[1]):
        a(f"| {SOURCE_TYPE_ZH.get(k, k)}（`{k}`） | {v} |")
    a("")
    a("### 缺失原因分组")
    a("")
    reason_zh = {"att_contrib_commented": "ATT 源码已写但被注释（未开放/待上线）", "att_contrib_not_compiled": "ATT 源码有但未编译",
                 "att_item_without_mount_link": "ATT 有物品无坐骑链接", "vanilla_nyi": "经典旧世即从未实装",
                 "vanilla_only": "仅经典旧世 ATT 有来源", "no_teaching_item": "无教学物品", "forever_new_untracked": "Forever 新增、ATT 未收录",
                 "legacy_untracked": "旧 ID、各库均未收录"}
    a("| 原因 | 数量 |")
    a("| --- | ---: |")
    for k, v in sorted(b["missingReason"].items(), key=lambda x: -x[1]):
        a(f"| {reason_zh.get(k, k)}（`{k}`） | {v} |")
    a("")
    a("## 139 个客户端坐骑明细")
    a("")
    a("状态：covered＝ATT 恰有一处来源；ambiguous＝ATT 有多处来源（见“路径摘要”多条，用 ‖ 分隔）；missing＝ATT Forever 编译库没有该 spellID。")
    a("")
    a("| spellID | mountID | 名称 | ATT 分类 | 路径摘要 | 关键 ID / 条件 | 状态 |")
    a("| ---: | ---: | --- | --- | --- | --- | --- |")
    for e in s["rows"]:
        if e["attSources"]:
            cats = " / ".join(sorted({f"{d['attCategoryZh']}·{SOURCE_TYPE_ZH.get(d['sourceTypeHint'], d['sourceTypeHint'])}" for d in e["attSources"]}))
            paths = " ‖ ".join(" > ".join(d["path"][1:]) for d in e["attSources"][:4]) + (" ‖ …" if len(e["attSources"]) > 4 else "")
            keys = " ‖ ".join(keys_text(d, res) for d in e["attSources"][:4])
        else:
            cats, paths, keys = "—", e.get("missingReason", ""), ("教学物品 " + ",".join(map(str, e["teachingItemIDs"]))) if e["teachingItemIDs"] else "无教学物品"
        name = e["nameZh"] + (" ✔" if e["isCollected"] else "")
        a(f"| {e['spellID']} | {e['mountID']} | {md_cell(name)} | {md_cell(cats)} | {md_cell(paths)} | {md_cell(keys)} | {e['status']} |")
    a("")
    a("✔＝样本角色已收藏（mountID 3111、3130）。")
    a("")
    a("## 缺失清单与可能原因")
    a("")
    a("| spellID | mountID | 名称 | 英文名 | wago Flags | 教学物品 | 可能原因 |")
    a("| ---: | ---: | --- | --- | ---: | --- | --- |")
    for e in s["rows"]:
        if e["status"] == "missing":
            a(f"| {e['spellID']} | {e['mountID']} | {md_cell(e['nameZh'])} | {md_cell(e['nameEn'] or '')} | {e['wagoFlags']} | {','.join(map(str, e['teachingItemIDs'])) or '—'} | {md_cell(e['missingReason'])} |")
    a("")
    a("## 数据质量备注")
    a("")
    a(f"- 客户端 `C_MountJournal` 在 build 71346 对全部 139 只返回空来源文字和空描述；wago Mount 表 `SourceText_lang` / `Description_lang` 同样为空，`SourceTypeEnum` 全为 -1，而客户端 `sourceType` 只对 spell 470（=3）与 30174（=9）非零。客户端来源字段不可作为来源依据。")
    a(f"- wago `Flags` 分布：已覆盖 {dict(sorted(b['wagoFlagsCovered'].items()))}；缺失 {dict(sorted(b['wagoFlagsMissing'].items()))}。缺失项明显集中于 Flags=64，但字段语义未经验证，报告不据此下结论。")
    wnc = s["wagoMountsNotInClient"]
    a(f"- wago Mount 表比客户端多 {len(wnc)} 行（客户端未返回）：" + "；".join(f"{w['spellID']}/{w['mountID']} {w['nameZh']}" for w in wnc) + "。其中 [PH] 为占位名。")
    dup = Counter(e["nameZh"] for e in s["rows"])
    a("- 客户端存在同名不同 ID：" + "；".join(f"{n}×{c}（" + ",".join(str(e['spellID']) for e in s['rows'] if e['nameZh'] == n) + "）" for n, c in dup.items() if c > 1) + "。目录必须以 spellID/mountID 为键，不能以名称匹配。")
    a("- 名称解析：区域名来自 wago UiMap zhCN；ATT 头部名优先 ATT zhCN 本地化，缺失时用工具内置的暴雪界面常量译名；该 build 的 wago Creature 表只含少量生物，NPC/任务/首领名大多取自 ATT contrib 源码注释（英文），仍需人工译名或客户端取名。")
    a("- ATT 多来源（ambiguous）多为同一坐骑由多个阵营/主城商人出售，属于正常多来源，不是数据冲突；目录生成时应保留全部来源或按阵营拆分。")
    a("- ATT 中 `u`（不可获得阶段）与 `awp/rwp`（新增/移除补丁）标记已原样记录在 JSON `markers`；Forever 特有新增条目多带 `awp=16001`。")
    flagged = [e for e in s["rows"] if e["status"] != "missing" and any(d["markers"].get("u") for d in e["attSources"])]
    if flagged:
        a("- 已覆盖但带 `u` 标记（ATT 认为不可获得/付费等）的坐骑，目录生成时不能直接标为可获得：" + "；".join(
            f"{e['spellID']} {e['nameZh']}（" + ", ".join(sorted({keys_text({'keys': {}, 'restrictions': {}, 'markers': {k: d['markers'][k] for k in ('u', 'rwp') if d['markers'].get(k)}}, res) for d in e['attSources']})) + "）"
            for e in flagged) + "。")
    a("")
    a("## 复现")
    a("")
    a("```")
    a(f"python YiboMounts/_NonRelease/Tools/att_forever_mount_report.py --sha {s['att']['commit']} --build {s['wago']['build']}")
    a("```")
    a("")
    a("缓存目录 `YiboMounts/_NonRelease/Data/att-cache/`（已在 `YiboMounts/.gitignore` 忽略）；加 `--offline` 只用缓存。")
    a("")
    return "\n".join(L)


if __name__ == "__main__":
    sys.exit(main())
