# Fase 8 — Importer dan Konten

**Tujuan:** semua data dari `Lanting_Guard_Data.xlsx` masuk ke game lewat dua langkah yang bisa diulang
setiap kali spreadsheet berubah:

1. `tools/xlsx_to_json.py` (Python) membaca `.xlsx` → `data/lanting_data.json`.
2. `tools/import_data.gd` (EditorScript Godot) membaca JSON → file `.tres` dan mengisi
   `default_run_config.tres`.

Kenapa dua langkah: Godot tidak bisa membaca `.xlsx`, sedangkan menulis `.tres` langsung dari Python
rawan salah nama properti. EditorScript memakai kelas aslinya (`TrashDefinition`, `CardResource`, ...),
jadi properti yang salah langsung muncul sebagai error di Output.

**Branch:** `feature/fase-8-importer-konten`

> **Catatan implementasi (sudah diterapkan di repo).**
> - Spreadsheet ada di `data/source/` (Fase 0) dan sudah punya kolom terstruktur Fase 0.3 serta sheet
>   `Peristiwa Opsi`, jadi importer tidak lagi menebak dari teks.
> - Selain `tools/import_data.gd` (dijalankan di editor), ada `tools/json_to_tres.py` yang menulis `.tres`
>   yang sama tanpa membuka Godot. Konten di repo dibuat dengan script ini.
> - Jukung baru memakai sprite placeholder lama (`unit_wall`, `unit_ranger`) sampai aset baru ada.
> - Selama stage Boss belum diisi, node Sumber Pencemaran memakai stage Hard dan tetap mengakhiri run
>   (commit `fix(run): boss node uses a hard stage ...`).

**Butuh:** Fase 2 (semua resource), Fase 4 (efek Barang), Fase 5 (modul), Fase 6 (efek Peristiwa,
`EventOptionResource` baru).

Hasil uji dengan spreadsheet saat ini (belum diubah oleh Fase 0.3):

```
WARN: Stage 'Boss' has no trash at all (decision 10: fill it in), skipped
WARN: Peristiwa 'Desa Bayan': option 'Beli Gerabah' has no effect text
WARN: Peristiwa 'Desa Bayan' is incomplete (decision 11), skipped
WARN: Peristiwa 'Eceng Gondok Tebal' is incomplete (decision 11), skipped

Wrote data/lanting_data.json: 15 trash, 6 jukung, 10 items, 7 modules, 6 stages, 4 events, 4 warnings
```

Semua nama lama (Baterai Aki, LimnoGuard, Jaring Ikan Bebas, "Tong minyak") sudah dipetakan, dan daftar
sampah tanpa awalan `Row N:` dimasukkan ke satu-satunya arus di gelombang itu.

---

## Langkah 8.1 — Konverter xlsx → JSON

### a. Persiapan

```bash
pip install openpyxl
```

Pastikan spreadsheet ada di `data/Lanting_Guard_Data.xlsx` (Fase 0.1) dan folder `data/` punya
`.gdignore` supaya Godot tidak mengimpor `.xlsx`.

> **Penting:** `.gdignore` membuat Godot mengabaikan **seluruh** folder `data/`, termasuk JSON-nya. Karena
> EditorScript membaca `res://data/lanting_data.json`, pindahkan `.gdignore` agar hanya xlsx yang
> diabaikan: buat subfolder `data/source/`, lalu pindahkan `Lanting_Guard_Data.xlsx` dan `.gdignore` ke sana.
> Script di bawah sudah membaca dari `data/source/Lanting_Guard_Data.xlsx`.

### b. File baru `tools/xlsx_to_json.py`

Aturan yang dipakai (kolom terstruktur Fase 0.3 diutamakan; jika kosong, dibaca dari teks):

| Sheet | Dibaca dari teks jika kolom terstruktur kosong |
|---|---|
| Sampah | HP `Invincible/3` → 3 (HP perisai Eceng Gondok); trait dari nama (Kardus, Aki Mobil, Jaring Ikan Bekas, LimnoGuard Rusak, Eceng Gondok) |
| Jukung | `Starter` di kolom harga → starter; `AoE` → AoE; "lob" di Special Trait → lob; spasi di Attack Zone → `.`, baris kosong dibuang |
| Barang | efek dari nama; target dari kolom Target; `Starter, 2 buah` → 2 di starter deck; "peristiwa" di catatan/harga → tidak dijual |
| Mod. Rumah | efek dari kata kunci deskripsi (Max HP, Max slot, Max energy, Starting energy, skip, dikunci); angka pertama sebagai nilai |
| Pertarungan | tier dari kata pertama nama; kategori: Easy → Pencemaran, Medium → keduanya, Hard → Pencemaran Besar, Boss → Sumber; baris/kolom 1-based → 0-based |
| Peristiwa | `Label (efek)` di tiap opsi; efek dari teks (`-5 HP`, `+25 Rongsokan`, `Peroleh 15 Rongsokan`, `Ganti 1 barang dengan X`, `Buang 1 cetak biru`, `[barang random]`, `[perabotan random]`, `nothing`); `Option N:` di Post-Option Dialogue; sheet **Peristiwa Opsi** dipakai jika ada |

Pasar Terapung dan Dermaga di sheet Peristiwa dilewati (punya scene sendiri di Fase 6.6 dan 6.7).

```python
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
        s["categories"] = [c.strip() for c in s.pop("category").split(",") if c.strip()]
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
```

**Cek:**

```bash
python tools/xlsx_to_json.py
```

Output sama dengan hasil uji di atas (jumlah WARN bisa lebih sedikit jika data sudah dilengkapi), dan
`data/lanting_data.json` terbentuk.

**Commit**
```bash
git add tools/xlsx_to_json.py data/lanting_data.json data/source/.gdignore
git commit -m "feat(tools): convert the data spreadsheet to json" -m "Fase 8.1"
```

---

## Langkah 8.2 — JSON → resource Godot

### File baru `tools/import_data.gd`

Yang dilakukan:
- File yang sudah ada **diperbarui**, bukan diganti, sehingga texture, `unit_scene`, dan isian manual
  tetap ada. Nilai trait sampah yang di-tuning manual juga dipertahankan selama jenis traitnya sama.
- Jukung baru tanpa `unit_scene` mengambil scene dari jukung pertama yang sudah punya.
- Lokasi: sampah `entities/trash/definitions/`, jukung `cards/units/`, Barang `cards/items/`, modul
  `levels/run/modules/`, stage `levels/combat/stages/`, Peristiwa `levels/resources/events/`.
- `default_run_config.tres` diisi: **Starting Deck** (jukung starter + Barang starter sesuai jumlahnya),
  **Stages**, **Item Pool** (Barang yang dijual; Jamu tidak), **Jukung Pool**, **Module Pool**,
  **Event Pool**.
- `validate()` setiap stage dicetak sebagai warning.

```gdscript
@tool
extends EditorScript
## Turns data/lanting_data.json (made by tools/xlsx_to_json.py) into .tres resources and
## fills default_run_config.tres. Run it from the Script editor: open this file → File → Run (Ctrl+Shift+X).
##
## Existing files are updated in place, so textures, scenes and anything set by hand stay.
## Safe to run again after every change to the spreadsheet.

const JSON_PATH := "res://data/lanting_data.json"
const TRASH_DIR := "res://entities/trash/definitions/"
const UNIT_DIR := "res://cards/units/"
const ITEM_DIR := "res://cards/items/"
const MODULE_DIR := "res://levels/run/modules/"
const STAGE_DIR := "res://levels/combat/stages/"
const EVENT_DIR := "res://levels/resources/events/"
const CONFIG_PATH := "res://levels/run/default_run_config.tres"

var _trash : Dictionary = {}  # id -> TrashDefinition
var _units : Dictionary = {}  # id -> CardResource
var _items : Dictionary = {}  # id -> CardResource
var _modules : Array[HouseModuleDefinition] = []
var _stages : Array[CombatStageDefinition] = []
var _events : Array[EventResource] = []
var _starting_deck : Array[CardResource] = []
var _shop_items : Array[CardResource] = []
var _errors : int = 0

func _run() -> void:
	var text := FileAccess.get_file_as_string(JSON_PATH)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Import: cannot read %s. Run tools/xlsx_to_json.py first." % JSON_PATH)
		return
	for dir in [TRASH_DIR, UNIT_DIR, ITEM_DIR, MODULE_DIR, STAGE_DIR, EVENT_DIR]:
		DirAccess.make_dir_recursive_absolute(dir)
	_import_trash(data["trash"])
	_import_units(data["jukung"])
	_import_items(data["items"])
	_import_modules(data["modules"])
	_import_stages(data["stages"])
	_import_events(data["events"])
	_fill_config()
	EditorInterface.get_resource_filesystem().scan()
	print("Import done: %d trash, %d jukung, %d items, %d modules, %d stages, %d events, %d errors" % [
		_trash.size(), _units.size(), _items.size(), _modules.size(), _stages.size(), _events.size(), _errors])

# ------------------------------------------------------------------ helpers

## Loads the existing file (keeps hand-set fields) or makes a new resource.
func _open(path : String, script_class) -> Resource:
	if ResourceLoader.exists(path):
		var existing := load(path)
		if existing and existing.get_script() == script_class:
			return existing
	return script_class.new()

## Sets a property, or reports it when the class does not have it (field renamed?).
func _put(res : Object, prop : String, value) -> void:
	if prop in res:
		res.set(prop, value)
	else:
		_errors += 1
		push_error("Import: %s has no property '%s'" % [res.get_script().resource_path, prop])

func _save(res : Resource, path : String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		_errors += 1
		push_error("Import: cannot save %s (error %d)" % [path, err])
		return
	res.take_over_path(path)

# ------------------------------------------------------------------ Sampah

func _import_trash(rows : Array) -> void:
	for row in rows:
		var path : String = TRASH_DIR + row["id"] + ".tres"
		var def : TrashDefinition = _open(path, TrashDefinition)
		def.display_name = row["name"]
		def.max_health = int(row["max_health"])
		def.speed_mult = float(row["speed_mult"])
		var traits : Array[TrashTrait] = []
		match row["trait"]:
			"energy_drop": traits.append(EnergyDropTrait.new())
			"explode": traits.append(ExplodeTrait.new())
			"net": traits.append(NetTrait.new())
			"enrage": traits.append(EnrageTrait.new())
			"water_hyacinth": traits.append(WaterHyacinthTrait.new())
			"": pass
			_: push_warning("Import: unknown trash trait '%s'" % row["trait"])
		# Keep hand-tuned trait values when the trait kind did not change.
		if def.traits.size() != traits.size() or (traits.size() > 0 and def.traits[0].get_script() != traits[0].get_script()):
			def.traits = traits
		_save(def, path)
		_trash[row["id"]] = def

# ------------------------------------------------------------------ Jukung

func _import_units(rows : Array) -> void:
	var template_scene : PackedScene = null
	for row in rows:
		var path : String = UNIT_DIR + row["id"] + ".tres"
		if ResourceLoader.exists(path) and load(path).get("unit_scene"):
			template_scene = load(path).unit_scene
			break
	for row in rows:
		var path : String = UNIT_DIR + row["id"] + ".tres"
		var card : CardResource = _open(path, CardResource)
		if card.card_id.is_empty():
			card.card_id = row["id"]
		card.card_name = row["name"]
		card.type = CardResource.CardType.UNIT
		_put(card, "description", row["description"])
		_put(card, "shop_price", int(row["price"]))
		card.unit_max_health = int(row["max_health"])
		card.unit_slot_cost = int(row["slot_cost"])
		card.unit_attack_damage = int(row["damage"])
		card.unit_attack_cooldown = float(row["cooldown"])
		card.unit_attack_pattern = row["pattern"]
		card.unit_target_mode = CardResource.TargetMode[row["target_mode"]]
		card.unit_projectile = CardResource.ProjectileKind[row["projectile"]]
		if card.get("unit_scene") == null and template_scene:
			card.unit_scene = template_scene
		_save(card, path)
		_units[row["id"]] = card
		if row["starter"]:
			_starting_deck.append(card)

# ------------------------------------------------------------------ Barang

func _import_items(rows : Array) -> void:
	for row in rows:
		var path : String = ITEM_DIR + row["id"] + ".tres"
		var card : CardResource = _open(path, CardResource)
		if card.card_id.is_empty():
			card.card_id = row["id"]
		card.card_name = row["name"]
		card.type = CardResource.CardType.ITEM
		_put(card, "description", row["description"])
		_put(card, "shop_price", int(row["price"]))
		card.energy_cost = int(row["energy_cost"])
		card.item_target = CardResource.ItemTarget[row["target"]]
		card.item_effect = _item_effect(card.item_effect, row)
		_save(card, path)
		_items[row["id"]] = card
		for i in int(row["starter_count"]):
			_starting_deck.append(card)
		if row["shop"]:
			_shop_items.append(card)

## Reuses the current effect when it is the right class, then writes the sheet's numbers.
func _item_effect(current : ItemEffect, row : Dictionary) -> ItemEffect:
	var scripts := {
		"mud_tile": MudTileEffect, "stun": StunEffect, "push": PushEffect, "pull": PullEffect,
		"heal": HealJukungEffect, "mark": MarkEffect, "shield": ShieldEffect,
		"move_jukung": MoveJukungEffect, "summon_raft": SummonRaftEffect, "jamu": JamuEffect,
	}
	if not scripts.has(row["effect"]):
		_errors += 1
		push_error("Import: unknown item effect '%s'" % row["effect"])
		return current
	var effect : ItemEffect = current if current and current.get_script() == scripts[row["effect"]] else scripts[row["effect"]].new()
	var value = row["value"]
	var duration = row["duration"]
	match row["effect"]:
		"mud_tile":
			if row["tile_duration"] != null: effect.tile_seconds = float(row["tile_duration"])
			if duration != null: effect.slow_seconds = float(duration)
			if value != null: effect.speed_delta = float(value)
		"stun":
			if duration != null: effect.seconds = float(duration)
		"push", "pull":
			if value != null: effect.tiles = int(value)
		"heal":
			if value != null: effect.amount = int(value)
		"mark":
			if duration != null: effect.seconds = float(duration)
			if value != null: effect.energy_reward = int(value)
		"shield":
			if duration != null: effect.seconds = float(duration)
			if value != null: effect.bonus_hp = int(value)
		"move_jukung":
			if value != null: effect.distance = int(value)
		"summon_raft":
			if value != null: effect.health = int(value)
		"jamu":
			if duration != null: effect.seconds = float(duration)
			if value != null: effect.energy = int(value)
	return effect

# ------------------------------------------------------------------ Mod. Rumah

func _import_modules(rows : Array) -> void:
	for row in rows:
		var path : String = MODULE_DIR + row["id"] + ".tres"
		var module : HouseModuleDefinition = _open(path, HouseModuleDefinition)
		module.module_id = String(row["id"]).replace("_", "-")
		module.display_name = row["name"]
		module.description = row["description"]
		module.price = int(row["price"])
		module.effect = HouseModuleDefinition.Effect[row["effect"]]
		module.value = int(row["value"])
		_save(module, path)
		_modules.append(module)

# ------------------------------------------------------------------ Pertarungan

func _import_stages(rows : Array) -> void:
	for row in rows:
		var path : String = STAGE_DIR + row["id"] + ".tres"
		var stage : CombatStageDefinition = _open(path, CombatStageDefinition)
		stage.display_name = row["name"]
		stage.tier = CombatStageDefinition.Tier[row["tier"]]
		var categories : Array[CombatStageDefinition.Category] = []
		for c in row["categories"]:
			categories.append(CombatStageDefinition.Category[c])
		stage.categories = categories
		stage.scrap_reward = int(row["scrap_reward"])
		var stones : Array[StoneDefinition] = []
		for s in row["stones"]:
			var stone := StoneDefinition.new()
			stone.cell = Vector2i(int(s["col"]), int(s["row"]))
			stone.direction = StoneDefinition.Direction[s["dir"]]
			stones.append(stone)
		stage.stones = stones
		var waves : Array[WaveDefinition] = []
		for w in row["waves"]:
			var wave := WaveDefinition.new()
			wave.spawn_interval = float(row["spawn_interval"])
			var arus_list : Array[ArusSpawn] = []
			for a in w["arus"]:
				var arus := ArusSpawn.new()
				arus.row = int(a["row"])
				var trash : Array[TrashDefinition] = []
				for id in a["trash"]:
					if _trash.has(id):
						trash.append(_trash[id])
					else:
						_errors += 1
						push_error("Import: stage %s uses unknown trash '%s'" % [row["id"], id])
				arus.trash = trash
				arus_list.append(arus)
			wave.arus = arus_list
			waves.append(wave)
		stage.waves = waves
		for problem in stage.validate():
			push_warning("Import: %s: %s" % [row["id"], problem])
		_save(stage, path)
		_stages.append(stage)

# ------------------------------------------------------------------ Peristiwa

func _import_events(rows : Array) -> void:
	for row in rows:
		var path : String = EVENT_DIR + row["id"] + ".tres"
		var event : EventResource = _open(path, EventResource)
		event.event_name = row["name"]
		event.description = row["dialogue"]
		var options : Array[EventOptionResource] = []
		for o in row["options"]:
			var option := EventOptionResource.new()
			option.option_text = o["label"]
			option.post_text = o["post_text"]
			var effects : Array[EventEffect] = []
			for e in o["effects"]:
				var effect := _event_effect(e)
				if effect:
					effects.append(effect)
			option.effects = effects
			options.append(option)
		event.options = options
		_save(event, path)
		_events.append(event)

func _event_effect(e : Dictionary) -> EventEffect:
	match e["type"]:
		"hp":
			var hp := HpEventEffect.new()
			hp.amount = int(e["amount"])
			return hp
		"scrap":
			var scrap := ScrapEventEffect.new()
			scrap.amount = int(e["amount"])
			return scrap
		"replace_item":
			var replace := ReplaceItemEventEffect.new()
			replace.card = _items.get(e["item"])
			if replace.card == null:
				_errors += 1
				push_error("Import: event uses unknown item '%s'" % e["item"])
			return replace
		"remove_blueprint":
			return RemoveBlueprintEventEffect.new()
		"swap_random_item":
			return SwapRandomItemEventEffect.new()
		"random_module":
			return RandomModuleEventEffect.new()
	_errors += 1
	push_error("Import: unknown event effect '%s'" % e["type"])
	return null

# ------------------------------------------------------------------ RunConfig

func _fill_config() -> void:
	var config : RunConfig = load(CONFIG_PATH)
	config.starting_deck = _starting_deck
	config.stages = _stages
	config.item_pool = _shop_items
	var jukung : Array[CardResource] = []
	for card in _units.values():
		jukung.append(card)
	config.jukung_pool = jukung
	config.module_pool = _modules
	config.event_pool = _events
	_save(config, CONFIG_PATH)
```

**Cek:**
1. Buka `tools/import_data.gd` di Script editor → *File → Run* (`Ctrl+Shift+X`).
2. Output: `Import done: 15 trash, 6 jukung, 10 items, 7 modules, 6 stages, 4 events, 0 errors`.
   Jika ada `has no property '...'`, nama field di resource kamu berbeda; samakan baris `_put(...)` itu.
3. Buka `cards/units/getek_katapel.tres`: Attack Pattern 5 baris, Target Mode `Aoe Tile`, Projectile `Lob`.
4. Buka `levels/combat/stages/hard_b.tres`: 3 gelombang, 3 batu, sampah terisi.
5. Jalankan run baru: deck awal = Sudur Sumpit, Patai Parang, Bola Lumpur, Lunta ×2, Ububan.
6. Jalankan importer **sekali lagi**: `git status` tidak menunjukkan perubahan isi (hanya jika data berubah).

**Commit**
```bash
git add tools/import_data.gd* entities/trash/definitions cards levels
git commit -m "feat(tools): import spreadsheet data into game resources" -m "Fase 8.2"
```

---

## Langkah 8.3 — Bersihkan konten placeholder

1. Hapus `.tres` lama yang tidak ada di sheet (cek dengan `git status` setelah import: file yang tidak
   disentuh importer adalah kandidat). Contoh dari fase sebelumnya: kartu uji di `cards/units/` dan
   `cards/items/` dengan nama bahasa Inggris, `palureka.tres`, `hujan_damak.tres`.
2. Sebelum menghapus, cari pemakainya: *FileSystem → klik kanan file → View Owners…*. Jika masih dipakai
   scene uji (`test_stage` di `combat_stage`), ganti ke `easy_a.tres`.
3. Kosongkan export `test_stage`/`test_modifier` di `combat_stage.tscn` jika tidak dipakai lagi (tetap
   berguna untuk F6).

**Cek:** *Project → Tools → Orphan Resource Explorer* tidak menunjukkan resource konten yang tertinggal;
F5 → satu run penuh dari peta sampai menang tanpa error di Output.

**Commit**
```bash
git add -A cards levels entities
git commit -m "chore(content): remove placeholder cards and events" -m "Fase 8.3"
```

---

## Langkah 8.4 — Isi konten yang masih kosong

Konten yang dilewati importer (lihat WARN). Lengkapi di spreadsheet, lalu jalankan ulang 8.1 dan 8.2:

| Konten | Yang perlu diisi | Sampai diisi |
|---|---|---|
| Boss (Sumber Pencemaran) | daftar sampah tiap `Row N:` di 3 gelombang | node Sumber Pencemaran tidak mendapat stage (warning `Tidak ada stage untuk kategori 2`). Untuk uji sementara: duplikat `hard_b.tres` → `boss_test.tres`, Categories `Sumber Pencemaran`, Tier `Boss`, masukkan ke **Stages** di config (importer akan menimpanya; hapus setelah Boss diisi) |
| Desa Bayan | efek opsi "Beli Gerabah" dan Post-Option Dialogue | event tidak muncul |
| Eceng Gondok Tebal | dialog dan opsi | event tidak muncul |
| Anak-Anak Pengumpul Rongsokan, Peracik Jamu | Post-Option Dialogue | event muncul tanpa teks setelah memilih |

**Commit** (setiap kali data diperbarui)
```bash
python tools/xlsx_to_json.py
# Godot: jalankan tools/import_data.gd
git add data levels cards entities
git commit -m "feat(content): <apa yang ditambahkan>" -m "Fase 8.4"
```

---

## Selesai Fase 8

Spreadsheet adalah satu-satunya sumber data. Alur perubahan data: edit `.xlsx` → `xlsx_to_json.py` →
`import_data.gd` → commit. `git log --oneline --grep "Fase 8"` menampilkan minimal 3 commit.
