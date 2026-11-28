"""Generate the ProfessionsProfit recipe map from local addon data.

Primary source: <client>\\Interface\\AddOns\\AtlasLootClassic\\Data\\Recipe.lua
    RECIPE_DATA.CLASSIC = { [itemID] = { profession, profRank, creationSpell }, ... }

Extra source (optional): addons/Mastercraft/RecipeData.lua
    ns.RECIPE_INFO = { ["Alchemy"] = { ["Elixir"] = { i = spell, p = itemID, s = skill, q = "id:skill,..." }, ... }, ... }
    Only items absent from AtlasLoot are added (Forever's own recipes and recipes
    AtlasLoot's CLASSIC block does not list). The spell id is the same creation
    spell AtlasLoot calls creationSpell; the two sources agree on every item they
    both contain.

Output: addons/ProfessionsProfit/Data/Recipes.lua
    ProfessionsProfitRecipes = { [itemID] = { spellID, requiredSkill, profession }, ... }

No network access; the client install and the repository are the only inputs.
Run once and commit the generated file (the addon must not depend on AtlasLoot
or Mastercraft at runtime).

Usage:
    python tools/build_recipe_map.py --source "<path to AtlasLootClassic/Data/Recipe.lua>"
    python tools/build_recipe_map.py --source "<...>" --extra-source addons/Mastercraft/RecipeData.lua
"""

import argparse
import collections
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT / "addons" / "ProfessionsProfit" / "Data" / "Recipes.lua"
DEFAULT_EXTRA = ROOT / "addons" / "Mastercraft" / "RecipeData.lua"

ENTRY_RE = re.compile(
    r"^\s*\[(\d+)\]\s*=\s*\{\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\},"
)
BLOCK_START = "RECIPE_DATA.CLASSIC"

MASTERCRAFT_SECTION_RE = re.compile(r'^\s*\["([^"]+)"\]\s*=\s*\{\s*$')
MASTERCRAFT_ENTRY_RE = re.compile(r'^\s*\["([^"]+)"\]\s*=\s*\{(.*)\},\s*$')
MASTERCRAFT_Q_RE = re.compile(r'\bq\s*=\s*"([^"]*)"')

# Local/custom realms mix vanilla ids with five- and six-digit ids, so only
# non-positive values are rejected here. Validity is checked in game: a recipe
# whose spell returns no schematic simply produces no tooltip line.
MAX_ITEM_ID = 10000000
MAX_SPELL_ID = 10000000


def parse_classic_block(text):
    entries = {}
    inside = False
    for line in text.splitlines():
        if not inside:
            if BLOCK_START in line and "{" in line:
                inside = True
            continue
        if line.startswith("}"):
            break
        match = ENTRY_RE.match(line)
        if not match:
            continue
        item_id, profession, prof_rank, spell_id = (int(group) for group in match.groups())
        if item_id <= 0 or item_id > MAX_ITEM_ID:
            continue
        if spell_id <= 0 or spell_id > MAX_SPELL_ID:
            continue
        entries[item_id] = (spell_id, prof_rank, profession)
    if not inside:
        raise ValueError("cannot find RECIPE_DATA.CLASSIC in the source file")
    if not entries:
        raise ValueError("no entries parsed from RECIPE_DATA.CLASSIC")
    return entries


def field(body, name):
    match = re.search(r"\b%s\s*=\s*(\d+)" % name, body)
    return int(match.group(1)) if match else None


def parse_mastercraft(text):
    """Parse Mastercraft/RecipeData.lua into a list of recipe entries.

    Each entry: { profession, name, spell, item, skill, extra = [(itemID, skill), ...] }.
    """
    entries = []
    section = None
    for line in text.splitlines():
        section_match = MASTERCRAFT_SECTION_RE.match(line)
        if section_match:
            section = section_match.group(1)
            continue
        entry_match = MASTERCRAFT_ENTRY_RE.match(line)
        if not entry_match or section is None:
            continue
        body = entry_match.group(2)
        spell = field(body, "i")
        if spell is None or spell <= 0 or spell > MAX_SPELL_ID:
            continue
        item = field(body, "p")
        if item is not None and (item <= 0 or item > MAX_ITEM_ID):
            item = None
        skill = field(body, "s") or 0
        extra = []
        q_match = MASTERCRAFT_Q_RE.search(body)
        if q_match:
            for pair in q_match.group(1).split(","):
                item_id, _, skill_id = pair.partition(":")
                try:
                    item_id = int(item_id)
                    skill_id = int(skill_id) if skill_id else skill
                except ValueError:
                    continue
                if 0 < item_id <= MAX_ITEM_ID:
                    extra.append((item_id, skill_id or skill))
        entries.append({
            "profession": section,
            "name": entry_match.group(1),
            "spell": spell,
            "item": item,
            "skill": skill,
            "extra": extra,
        })
    if not entries:
        raise ValueError("no entries parsed from RECIPE_INFO")
    return entries


def merge_mastercraft(entries, mastercraft):
    """Add every Mastercraft recipe item missing from the AtlasLoot map.

    The profession index is only informational (Core keeps it on the details
    table); take the value AtlasLoot uses for the same profession when there is
    an overlapping recipe, otherwise 0.
    """
    by_profession = collections.defaultdict(collections.Counter)
    for entry in mastercraft:
        if entry["item"] is not None and entry["item"] in entries:
            by_profession[entry["profession"]][entries[entry["item"]][2]] += 1
    profession_index = {
        profession: counter.most_common(1)[0][0]
        for profession, counter in by_profession.items() if counter
    }

    added = 0
    for entry in mastercraft:
        index = profession_index.get(entry["profession"], 0)
        item = entry["item"]
        if item is not None and item not in entries:
            entries[item] = (entry["spell"], entry["skill"], index)
            added += 1
        for item_id, skill in entry["extra"]:
            if item_id not in entries:
                entries[item_id] = (entry["spell"], skill, index)
                added += 1
    return added


def render(entries, extra_source):
    lines = [
        "-- Data/Recipes.lua | ProfessionsProfit | WoW Forever 1.60.1 (interface 16001)",
        "-- GENERATED FILE - do not edit by hand.",
        "-- Source: AtlasLootClassic/Data/Recipe.lua (RECIPE_DATA.CLASSIC)",
    ]
    if extra_source:
        lines.append("-- Extra:  %s (recipes missing from AtlasLoot)" % extra_source)
    lines += [
        "-- Generator: python tools/build_recipe_map.py",
        "-- [itemID] = { creationSpell, requiredSkill, professionIndex }",
        "-- itemID is the auctionable recipe item (Recipe: / Pattern: / Plans: ...),",
        "-- creationSpell is the C_TradeSkillUI recipe id used by GetRecipeSchematic.",
        "",
        "ProfessionsProfitRecipes = {",
    ]
    for item_id in sorted(entries):
        spell_id, prof_rank, profession = entries[item_id]
        lines.append("    [%d] = { %d, %d, %d }," % (item_id, spell_id, prof_rank, profession))
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, help="path to AtlasLootClassic/Data/Recipe.lua")
    parser.add_argument(
        "--extra-source",
        default=str(DEFAULT_EXTRA) if DEFAULT_EXTRA.is_file() else "",
        help="optional path to Mastercraft/RecipeData.lua (default: %s)" % DEFAULT_EXTRA,
    )
    parser.add_argument(
        "--no-extra-source",
        action="store_true",
        help="only use AtlasLoot (skip Mastercraft recipes)",
    )
    parser.add_argument("--out", default=str(DEFAULT_OUT), help="output Lua file")
    args = parser.parse_args()
    if args.no_extra_source:
        args.extra_source = ""

    source_path = pathlib.Path(args.source)
    text = source_path.read_text(encoding="utf-8", errors="replace")
    entries = parse_classic_block(text)
    atlas_count = len(entries)

    extra_source = ""
    added = 0
    if args.extra_source:
        extra_path = pathlib.Path(args.extra_source)
        if not extra_path.is_file():
            raise ValueError("extra source not found: %s" % extra_path)
        extra_text = extra_path.read_text(encoding="utf-8", errors="replace")
        added = merge_mastercraft(entries, parse_mastercraft(extra_text))
        extra_source = "addons/Mastercraft/RecipeData.lua"

    out_path = pathlib.Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(render(entries, extra_source), encoding="utf-8", newline="\n")

    print("atlas entries: %d" % atlas_count)
    if extra_source:
        print("mastercraft extra entries added: %d" % added)
    print("total entries: %d" % len(entries))
    print("written: %s (%d bytes)" % (out_path, out_path.stat().st_size))
    sample = 3681
    if sample in entries:
        print("check: [%d] = %s" % (sample, entries[sample]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
