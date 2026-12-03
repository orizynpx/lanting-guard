#!/usr/bin/env python3
"""Convert data/Lanting_Guard_Data.xlsx into data/lanting_data.json.

Godot cannot read .xlsx, so this script turns the sheets into plain JSON. The Godot
EditorScript tools/import_data.gd then turns that JSON into .tres resources.

Usage (from the project root):
    python tools/xlsx_to_json.py
    python tools/xlsx_to_json.py path/to/data.xlsx path/to/out.json

Needs: pip install openpyxl
Structured columns from Fase 0.3 are used when present; otherwise values are read from
the free-text columns with the fallback rules below. Every guess is printed as a WARN line.
"""
import json
import re
import sys
from pathlib import Path

import openpyxl

DEFAULT_IN = Path("data/source/Lanting_Guard_Data.xlsx")
DEFAULT_OUT = Path("data/lanting_data.json")

# Decision 9 (Fase 0.4): default prices.
PRICE_JUKUNG = 60
PRICE_ITEM = 25
PRICE_MODULE = 50

# Fase 0.2: old names still found in some sheets.
NAME_ALIASES = {
    "baterai aki": "Aki Mobil",
    "limnoguard": "LimnoGuard Rusak",
    "jaring ikan bebas": "Jaring Ikan Bekas",
}

TRASH_TRAIT_BY_NAME = {
    "Kardus": "energy_drop",
    "Aki Mobil": "explode",
    "Jaring Ikan Bekas": "net",
    "LimnoGuard Rusak": "enrage",
    "Eceng Gondok": "water_hyacinth",
}

ITEM_EFFECT_BY_NAME = {
    "Bola Lumpur": "mud_tile",
    "Lunta": "stun",
    "Ububan": "push",
    "Palu": "heal",
    "Senter": "mark",
    "Dapra": "shield",
    "Dayung": "move_jukung",
    "Kait Tarik Tambang": "pull",
    "Rakit Bambu": "summon_raft",
    "Jamu/Obat Kuat": "jamu",
}

ITEM_TARGET = {"1 tile": "TILE", "1 enemy": "TRASH", "1 jukung": "JUKUNG", "pemain": "PLAYER"}

warnings = []


def warn(msg):
    warnings.append(msg)
    print("WARN:", msg)


def slug(name):
    name = re.sub(r"\(.*?\)", "", name)          # "Tempat Sampah (Recycling Bin)" -> "Tempat Sampah"
    name = name.split("/")[0]  # "Jamu/Obat Kuat" -> "Jamu"
    return re.sub(r"[^a-z0-9]+", "_", name.strip().lower()).strip("_")


def clean(value):
    if value is None:
        return ""
    return str(value).strip()


def first_number(text, default=None):
    m = re.search(r"-?\d+(?:[.,]\d+)?", clean(text))
    return float(m.group().replace(",", ".")) if m else default


def rows(ws):
    """Yield dicts keyed by the header row; stops treating rows as data when a new header appears."""
    it = ws.iter_rows(values_only=True)
    header = [clean(h) for h in next(it)]
    for r in it:
        if all(c is None for c in r):
            continue
        if clean(r[0]) == header[0]:  # repeated header (sheet "Peristiwa")
            continue
        yield {header[i]: r[i] for i in range(min(len(header), len(r))) if header[i]}


def canonical_trash(name, known):
    name = name.strip()
    alias = NAME_ALIASES.get(name.lower())
    if alias:
        return alias
    for k in known:
        if k.lower() == name.lower():
            return k
    return name


# ---------------------------------------------------------------- Sampah
def read_trash(ws):
    result = []
    for r in rows(ws):
        name = clean(r.get("Name"))
        if not name or name.startswith("["):
            continue
        name = canonical_trash(name, [])
        hp_text = clean(r.get("Max HP"))
        hp = first_number(hp_text.split("/")[-1], 1)  # "Invincible/3" -> 3 (shield HP)
        trait = clean(r.get("Trait Key")) or TRASH_TRAIT_BY_NAME.get(name, "")
        if not clean(r.get("Trait Key")) and clean(r.get("Special Trait")) and not trait:
            warn(f"Sampah '{name}': trait text has no trait key")
        result.append({
            "id": slug(name),
            "name": name,
            "max_health": int(hp),
            "speed_mult": float(r.get("Speed Mult") or 1.0),
            "trait": trait,
        })
    return result


# ---------------------------------------------------------------- Jukung
def attack_pattern(cell):
    """Keep leading spaces (they align the columns), write empty cells as '.', drop empty rows."""
    lines = [line.rstrip().replace(" ", ".") for line in str(cell or "").split("\n")]
    lines = [line for line in lines if line.strip(".")]
    return "\n".join(lines)


def read_jukung(ws):
    result = []
    for r in rows(ws):
        name = clean(r.get("Nama Jukung"))
        if not name:
            continue
        price_cell = clean(r.get("Purchase Price"))
        starter = clean(r.get("Starter")).lower() in ("yes", "ya", "true", "1") or price_cell.lower() == "starter"
        mode = clean(r.get("Target Mode")).lower()
        projectile = clean(r.get("Projectile")).upper()
        if not projectile:
            projectile = "LOB" if "lob" in clean(r.get("Special Trait")).lower() else "STRAIGHT"
        pattern = attack_pattern(r.get("Attack Zone"))
        result.append({
            "id": slug(name),
            "name": name,
            "max_health": int(first_number(r.get("Max HP"), 1)),
            "slot_cost": int(first_number(r.get("Slot Usage"), 1)),
            "damage": int(first_number(r.get("Damage"), 1)),
            "cooldown": float(first_number(r.get("Attack Interval (seconds)"), 1.0)),
            "pattern": pattern,
            "target_mode": "AOE_TILE" if "aoe" in mode else "SINGLE",
            "projectile": projectile,
            "description": clean(r.get("Special Trait")),
            "price": int(first_number(price_cell, PRICE_JUKUNG)) if not starter else PRICE_JUKUNG,
            "starter": starter,
        })
    return result


# ---------------------------------------------------------------- Barang
def read_items(ws):
    result = []
    for r in rows(ws):
        name = clean(r.get("Name"))
        if not name:
            continue
        effect = clean(r.get("Effect Key")) or ITEM_EFFECT_BY_NAME.get(name, "")
        if not effect:
            warn(f"Barang '{name}': no effect key, skipped")
            continue
        target = ITEM_TARGET.get(clean(r.get("Target")).lower())
        if target is None:
            warn(f"Barang '{name}': unknown target '{clean(r.get('Target'))}', using TRASH")
            target = "TRASH"
        note = clean(r.get("Catatan"))
        price_text = clean(r.get("Purchase Price"))
        starter_count = int(first_number(r.get("Starter Count"), 0) or 0)
        if not starter_count and note.lower().startswith("starter"):
            starter_count = int(first_number(note, 1))
        duration_text = clean(r.get("Duration")) or clean(r.get("Effect Duration (seconds)"))
        tile_text = clean(r.get("Tile Duration"))
        if not tile_text and "durasi tile" in duration_text:
            tile_text = duration_text
        result.append({
            "id": slug(name),
            "name": name.split("/")[-1] if "/" in name else name,
            "energy_cost": int(first_number(r.get("Energy Cost"), 0)),
            "target": target,
            "effect": effect,
            "value": first_number(r.get("Value")),
            "duration": first_number(duration_text) if "durasi tile" not in duration_text else None,
            "tile_duration": first_number(tile_text),
            "description": clean(r.get("In-Game Description")) or clean(r.get("Effect Description")).split("\n")[0],
            "price": int(first_number(price_text, PRICE_ITEM)),
            "starter_count": starter_count,
            # Jamu: "Hanya bisa didapatkan dari peristiwa" -> not sold, not a reward.
            "shop": "peristiwa" not in (note + price_text).lower(),
        })
    return result


# ---------------------------------------------------------------- Mod. Rumah
def module_effect(text):
    t = text.lower()
    if "max hp" in t:
        return "MAX_HP"
    if "max slot" in t:
        return "MAX_SLOTS"
    if "max energy" in t:
        return "MAX_ENERGY"
    if "starting energy" in t:
        return "WAVE_ENERGY"
    if "skip" in t:
        return "SKIP_REWARD_SCRAP"
    if "dikunci" in t or "karam" in t:
        return "THERMAL_PASTE"
    return ""


def read_modules(ws):
    result = []
    for r in rows(ws):
        name = clean(r.get("Name"))
        if not name:
            continue
        desc = clean(r.get("Effect Description"))
        effect = clean(r.get("Effect Key")).upper() or module_effect(desc)
        if not effect:
            warn(f"Mod. Rumah '{name}': unknown effect, skipped")
            continue
        value = first_number(r.get("Value"))
        if value is None:
            value = 1 if effect == "THERMAL_PASTE" else first_number(desc, 1)
        result.append({
            "id": "recycling_bin" if "recycling bin" in name.lower() else slug(name),  # matches Fase 5.3 file
            "name": re.sub(r"\s*\(.*?\)", "", name).strip(),
            "description": clean(r.get("In-Game Description")) or desc,
            "effect": effect,
            "value": int(value),
            "price": int(first_number(r.get("Purchase Price"), PRICE_MODULE)),
        })
    return result


# ---------------------------------------------------------------- Pertarungan
TIERS = {"easy": "EASY", "medium": "MEDIUM", "hard": "HARD", "boss": "BOSS"}


def parse_rows(text):
    return [int(n) - 1 for n in re.findall(r"Row\s*(\d+)", clean(text), re.I)]


def parse_stones(text):
    stones = []
    for row, col, d in re.findall(r"Row\s*(\d+)\s*Col\s*(\d+)\s*\(\s*(Up|Down)\s*\)", clean(text), re.I):
        stones.append({"row": int(row) - 1, "col": int(col) - 1, "dir": d.upper()})
    return stones


def parse_enemies(text, arus_rows, known, stage):
    """'Row 2:A, B\\nRow 4:C' or plain 'A, B' (single arus) -> {row: [names]}."""
    result = {}
    text = clean(text)
    if not text:
        return result
    if not re.search(r"Row\s*\d+\s*:", text, re.I):
        if len(arus_rows) != 1:
            warn(f"{stage}: enemy list has no 'Row N:' prefix and {len(arus_rows)} arus; using row {arus_rows[0] + 1}")
        text = f"Row {arus_rows[0] + 1}:{text}"
    for row, names in re.findall(r"Row\s*(\d+)\s*:([^\n]*)", text, re.I):
        trash = []
        for n in names.split(","):
            n = n.strip()
            if not n:
                continue
            c = canonical_trash(n, known)
            if c not in known:
                warn(f"{stage}: unknown trash '{n}', skipped")
                continue
            trash.append(slug(c))
        result[int(row) - 1] = trash
    return result


def read_stages(ws, known_trash):
    stages = []
    current = None
    for r in rows(ws):
        name = clean(r.get("Name"))
        if name:
            current = {
                "id": slug(name),
                "name": name,
                "tier": clean(r.get("Tier")).upper() or TIERS.get(name.split()[0].lower(), "EASY"),
                "category": clean(r.get("Category")).upper(),
                "spawn_interval": float(first_number(r.get("Spawn Interval"), 2.0)),
                "scrap_reward": int(first_number(r.get("Reward"), 0) or 0),
                "stones": parse_stones(r.get("Boulder Positions")),
                "waves": [],
            }
            stages.append(current)
        if current is None:
            continue
        arus_rows = parse_rows(r.get("Current (Arus) Positions"))
        enemies = parse_enemies(r.get("Enemy Array"), arus_rows or [0], known_trash, current["name"])
        arus = []
        for row in arus_rows:
            if row not in enemies:
                warn(f"{current['name']} {clean(r.get('Waves'))}: arus row {row + 1} has no trash list")
            arus.append({"row": row, "trash": enemies.get(row, [])})
        for row in enemies:
            if row not in arus_rows:
                warn(f"{current['name']} {clean(r.get('Waves'))}: trash listed on row {row + 1} which is not an arus")
        current["waves"].append({"arus": arus})

    result = []
    for s in stages:
        total = sum(len(a["trash"]) for w in s["waves"] for a in w["arus"])
        if total == 0:
            warn(f"Stage '{s['name']}' has no trash at all (decision 10: fill it in), skipped")
            continue
        if not s["category"]:
            # Decision 2: Easy -> Pencemaran; Medium/Hard -> Pencemaran and Pencemaran Besar; Boss -> Sumber.
            s["category"] = {
                "EASY": "PENCEMARAN",
                "MEDIUM": "PENCEMARAN,PENCEMARAN_BESAR",
                "HARD": "PENCEMARAN_BESAR",
                "BOSS": "SUMBER_PENCEMARAN",
            }[s["tier"]]
        s["categories"] = [c.strip().replace(" ", "_") for c in s.pop("category").split(",") if c.strip()]
        result.append(s)
    return result


# ---------------------------------------------------------------- Peristiwa
SKIP_EVENTS = {"Pasar Terapung", "Dermaga"}  # handled by their own scenes (Fase 6.6, 6.7)


def parse_event_effects(text, item_names, event):
    """Free text like '-5 HP. Ganti 1 barang dengan Lunta.' -> list of effect dicts."""
    t = clean(text)
    effects = []
    if not t or "nothing" in t.lower():
        return effects
    for amount in re.findall(r"([+-]\s*\d+)\s*HP", t):
        effects.append({"type": "hp", "amount": int(amount.replace(" ", ""))})
    for amount in re.findall(r"([+-]\s*\d+)\s*Rongsokan", t):
        effects.append({"type": "scrap", "amount": int(amount.replace(" ", ""))})
    for amount in re.findall(r"Peroleh\s+(\d+)\s*Rongsokan", t, re.I):
        effects.append({"type": "scrap", "amount": int(amount)})
    m = re.search(r"Ganti 1 barang dengan ([^.\]\[]+)", t, re.I)
    if m:
        item = m.group(1).strip()
        match = next((i for i in item_names if item.lower() in i.lower() or i.lower() in item.lower()), None)
        if match is None:
            warn(f"Peristiwa '{event}': unknown item '{item}'")
        else:
            effects.append({"type": "replace_item", "item": item_names[match]})
    if re.search(r"Buang 1 cetak biru", t, re.I):
        effects.append({"type": "remove_blueprint"})
    if re.search(r"\[barang random", t, re.I):
        effects.append({"type": "swap_random_item"})
    if re.search(r"perabotan random|modul", t, re.I):
        effects.append({"type": "random_module"})
    return effects


def read_events(ws, item_names, options_ws=None):
    structured = {}
    if options_ws is not None:
        for r in rows(options_ws):
            ev = clean(r.get("Event"))
            if not ev:
                continue
            effects = []
            for part in clean(r.get("Effects")).split(";"):
                part = part.strip()
                if not part or part == "nothing":
                    continue
                key, _, arg = part.partition(":")
                key = key.strip()
                if key in ("hp", "scrap"):
                    effects.append({"type": key, "amount": int(arg)})
                elif key == "replace_item":
                    effects.append({"type": key, "item": item_names.get(arg.strip(), slug(arg))})
                else:
                    effects.append({"type": key})
            structured.setdefault(ev, []).append({
                "label": clean(r.get("Label")),
                "effects": effects,
                "post_text": clean(r.get("Post Text")),
            })

    result = []
    for r in rows(ws):
        name = clean(r.get("Name"))
        if not name or name in SKIP_EVENTS:
            continue
        dialogue = clean(r.get("Dialogue"))
        if name in structured:
            options = structured[name]
        else:
            post = {}
            for n, txt in re.findall(r"Option\s*(\d+)\s*:\s*(.*?)(?=\nOption\s*\d+\s*:|\Z)", clean(r.get("Post-Option Dialogue")), re.S):
                post[int(n)] = txt.strip()
            options = []
            complete = True
            for i in range(1, 5):
                raw = clean(r.get(f"Option {i}"))
                if not raw:
                    continue
                m = re.match(r"(.*?)\s*\((.*)\)\.?\s*$", raw, re.S)
                if not m:
                    warn(f"Peristiwa '{name}': option '{raw}' has no effect text")
                    complete = False
                    continue
                options.append({
                    "label": m.group(1).strip(),
                    "effects": parse_event_effects(m.group(2), item_names, name),
                    "post_text": post.get(i, ""),
                })
            if not complete:
                options = []
        if not dialogue or len(options) < 2:
            warn(f"Peristiwa '{name}' is incomplete (decision 11), skipped")
            continue
        result.append({"id": slug(name), "name": name, "dialogue": dialogue, "options": options})
    return result


def main():
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_IN
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_OUT
    wb = openpyxl.load_workbook(src, data_only=True)

    trash = read_trash(wb["Sampah"])
    jukung = read_jukung(wb["Jukung"])
    items = read_items(wb["Barang"])
    modules = read_modules(wb["Mod. Rumah"])
    stages = read_stages(wb["Pertarungan"], [t["name"] for t in trash])
    events = read_events(
        wb["Peristiwa"],
        {i["name"]: i["id"] for i in items},  # card name -> id
        wb["Peristiwa Opsi"] if "Peristiwa Opsi" in wb.sheetnames else None,
    )

    data = {"trash": trash, "jukung": jukung, "items": items, "modules": modules,
            "stages": stages, "events": events}
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"\nWrote {out}: {len(trash)} trash, {len(jukung)} jukung, {len(items)} items, "
          f"{len(modules)} modules, {len(stages)} stages, {len(events)} events, {len(warnings)} warnings")


if __name__ == "__main__":
    main()
