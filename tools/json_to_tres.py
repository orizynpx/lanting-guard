#!/usr/bin/env python3
"""Write Godot .tres files from data/lanting_data.json without opening the Godot editor.

Does the same as tools/import_data.gd (the in-editor importer); use whichever is handier.
Existing files keep their uid, texture and unit_scene.

Usage (from the project root):
    python tools/json_to_tres.py . data/lanting_data.json            # everything
    python tools/json_to_tres.py . data/lanting_data.json items,config  # only some parts
Parts: trash, stages, cards (units + items), units, items, modules, events, config.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1])
DATA = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
ONLY = set(sys.argv[3].split(",")) if len(sys.argv) > 3 else None

S = {
    "TrashDefinition": "res://entities/trash/trash_definition.gd",
    "TrashTrait": "res://entities/trash/traits/trash_trait.gd",
    "energy_drop": "res://entities/trash/traits/energy_drop_trait.gd",
    "explode": "res://entities/trash/traits/explode_trait.gd",
    "net": "res://entities/trash/traits/net_trait.gd",
    "enrage": "res://entities/trash/traits/enrage_trait.gd",
    "water_hyacinth": "res://entities/trash/traits/water_hyacinth_trait.gd",
    "CombatStageDefinition": "res://levels/combat/combat_stage_definition.gd",
    "StoneDefinition": "res://levels/combat/stone_definition.gd",
    "WaveDefinition": "res://levels/combat/wave_definition.gd",
    "ArusSpawn": "res://levels/combat/arus_spawn.gd",
    "CardResource": "res://cards/card_resource.gd",
    "ItemEffect": "res://cards/effects/item_effect.gd",
    "HouseModuleDefinition": "res://levels/run/house_module_definition.gd",
    "EventResource": "res://levels/resources/event_resource.gd",
    "EventOptionResource": "res://levels/resources/event_option_resource.gd",
    "EventEffect": "res://levels/resources/effects/event_effect.gd",
    "RunConfig": "res://levels/run/run_config.gd",
}
ITEM_EFFECT = {
    "mud_tile": ("MudTileEffect", "res://cards/effects/mud_tile_effect.gd"),
    "stun": ("StunEffect", "res://cards/effects/stun_effect.gd"),
    "push": ("PushEffect", "res://cards/effects/push_effect.gd"),
    "pull": ("PullEffect", "res://cards/effects/pull_effect.gd"),
    "heal": ("HealJukungEffect", "res://cards/effects/heal_jukung_effect.gd"),
    "mark": ("MarkEffect", "res://cards/effects/mark_effect.gd"),
    "shield": ("ShieldEffect", "res://cards/effects/shield_effect.gd"),
    "move_jukung": ("MoveJukungEffect", "res://cards/effects/move_jukung_effect.gd"),
    "summon_raft": ("SummonRaftEffect", "res://cards/effects/summon_raft_effect.gd"),
    "jamu": ("JamuEffect", "res://cards/effects/jamu_effect.gd"),
}
EVENT_EFFECT = {
    "hp": "res://levels/resources/effects/hp_event_effect.gd",
    "scrap": "res://levels/resources/effects/scrap_event_effect.gd",
    "replace_item": "res://levels/resources/effects/replace_item_event_effect.gd",
    "remove_blueprint": "res://levels/resources/effects/remove_blueprint_event_effect.gd",
    "swap_random_item": "res://levels/resources/effects/swap_random_item_event_effect.gd",
    "random_module": "res://levels/resources/effects/random_module_event_effect.gd",
}
CARD_TYPE = {"ITEM": 0, "UNIT": 1}
TARGET_MODE = {"SINGLE": 0, "AOE_TILE": 1}
PROJECTILE = {"STRAIGHT": 0, "LOB": 1}
ITEM_TARGET = {"TILE": 0, "TRASH": 1, "JUKUNG": 2, "PLAYER": 3}
CATEGORY = {"PENCEMARAN": 0, "PENCEMARAN_BESAR": 1, "SUMBER_PENCEMARAN": 2}
TIER = {"EASY": 0, "MEDIUM": 1, "HARD": 2, "BOSS": 3}
DIRECTION = {"UP": 0, "DOWN": 1}
MODULE_EFFECT = {"MAX_HP": 0, "MAX_SLOTS": 1, "MAX_ENERGY": 2, "WAVE_ENERGY": 3, "SKIP_REWARD_SCRAP": 4, "THERMAL_PASTE": 5}

DIRS = {
    "trash": "entities/trash/definitions/",
    "units": "cards/units/",
    "items": "cards/items/",
    "modules": "levels/run/modules/",
    "stages": "levels/combat/stages/",
    "events": "levels/resources/events/",
}


def q(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def num(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    v = float(v)
    return str(int(v)) + ".0" if v.is_integer() else repr(v)


class Res:
    """Builds one .tres file."""

    def __init__(self, script_class, script_path, keep_ext=None):
        self.script_class = script_class
        self.ext = {}      # path -> (type, id)
        self.ext_lines = []
        self.subs = []     # text blocks
        self.n = 0
        for line in keep_ext or []:
            m = re.search(r'path="([^"]+)" id="([^"]+)"', line)
            self.ext[m.group(1)] = m.group(2)
            self.ext_lines.append(line)
        self.script = self.ext_ref(script_path)
        self.props = [f"script = {self.script}"]

    def ext_ref(self, path, rtype="Script"):
        if path not in self.ext:
            rid = f"{len(self.ext) + 1}_{re.sub(r'[^a-z0-9]', '', path.split('/')[-1].split('.')[0])[:8]}"
            while rid in self.ext.values():
                rid += "x"
            self.ext[path] = rid
            self.ext_lines.append(f'[ext_resource type="{rtype}" path="{path}" id="{rid}"]')
        return f'ExtResource("{self.ext[path]}")'

    def sub(self, script_path, props):
        self.n += 1
        sid = f"Resource_{self.n:03d}"
        lines = [f'[sub_resource type="Resource" id="{sid}"]', f"script = {self.ext_ref(script_path)}"]
        lines += [f"{k} = {v}" for k, v in props]
        self.subs.append("\n".join(lines))
        return f'SubResource("{sid}")'

    def set(self, key, value):
        self.props.append(f"{key} = {value}")

    def typed_array(self, base_script_path, items, rtype="Script"):
        return f"Array[{self.ext_ref(base_script_path, rtype)}]([{', '.join(items)}])"

    def text(self):
        out = [f'[gd_resource type="Resource" script_class="{self.script_class}" format=3]', ""]
        out += self.ext_lines + [""]
        for s in self.subs:
            out += [s, ""]
        out += ["[resource]"] + self.props
        return "\n".join(out) + "\n"


def existing_keep(path, keys):
    """ext_resource lines and property lines to keep from an existing file (texture, unit_scene)."""
    p = ROOT / path
    if not p.exists():
        return [], []
    text = p.read_text(encoding="utf-8")
    ext_by_id = {}
    for line in text.splitlines():
        m = re.match(r'\[ext_resource type="(\w+)".*id="([^"]+)"\]', line)
        if m:
            ext_by_id[m.group(2)] = line
    keep_ext, keep_props = [], []
    body = text.split("[resource]", 1)[1] if "[resource]" in text else ""
    for line in body.splitlines():
        for key in keys:
            if line.startswith(key + " = "):
                keep_props.append(line)
                for rid in re.findall(r'ExtResource\("([^"]+)"\)', line):
                    if rid in ext_by_id and ext_by_id[rid] not in keep_ext:
                        keep_ext.append(ext_by_id[rid])
    return keep_ext, keep_props


def write(path, res):
    p = ROOT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    text = res.text()
    if p.exists():
        uid = re.search(r'uid="(uid://[^"]+)"', p.read_text(encoding="utf-8").splitlines()[0])
        if uid:
            text = text.replace("format=3]", f'format=3 uid="{uid.group(1)}"]', 1)
    p.write_text(text, encoding="utf-8")


def res_path(path):
    return "res://" + path


# ------------------------------------------------------------------ builders
def build_trash():
    for t in DATA["trash"]:
        path = DIRS["trash"] + t["id"] + ".tres"
        keep_ext, keep_props = existing_keep(path, ["texture", "hit_sfx", "destroy_sfx"])
        r = Res("TrashDefinition", S["TrashDefinition"], keep_ext)
        r.set("display_name", q(t["name"]))
        r.set("max_health", num(int(t["max_health"])))
        r.set("speed_mult", num(float(t["speed_mult"])))
        for line in keep_props:
            r.props.append(line)
        traits = [r.sub(S[t["trait"]], [])] if t["trait"] else []
        r.set("traits", r.typed_array(S["TrashTrait"], traits))
        write(path, r)


def build_stages():
    for st in DATA["stages"]:
        path = DIRS["stages"] + st["id"] + ".tres"
        r = Res("CombatStageDefinition", S["CombatStageDefinition"])
        r.set("display_name", q(st["name"]))
        r.set("categories", f"Array[int]([{', '.join(str(CATEGORY[c]) for c in st['categories'])}])")
        r.set("tier", str(TIER[st["tier"]]))
        stones = [r.sub(S["StoneDefinition"], [("cell", f"Vector2i({s['col']}, {s['row']})"),
                                               ("direction", str(DIRECTION[s["dir"]]))]) for s in st["stones"]]
        r.set("stones", r.typed_array(S["StoneDefinition"], stones))
        waves = []
        for w in st["waves"]:
            arus = []
            for a in w["arus"]:
                trash = [r.ext_ref(res_path(DIRS["trash"] + t + ".tres"), "Resource") for t in a["trash"]]
                arus.append(r.sub(S["ArusSpawn"], [("row", str(a["row"])),
                                                   ("trash", r.typed_array(S["TrashDefinition"], trash))]))
            waves.append(r.sub(S["WaveDefinition"], [("arus", r.typed_array(S["ArusSpawn"], arus)),
                                                     ("spawn_interval", num(float(st["spawn_interval"])))]))
        r.set("waves", r.typed_array(S["WaveDefinition"], waves))
        r.set("scrap_reward", str(st["scrap_reward"]))
        write(path, r)


def item_effect_props(it):
    v, d = it["value"], it["duration"]
    p = []
    e = it["effect"]
    if e == "mud_tile":
        if v is not None: p.append(("speed_delta", num(float(v))))
        if d is not None: p.append(("slow_seconds", num(float(d))))
        if it["tile_duration"] is not None: p.append(("tile_seconds", num(float(it["tile_duration"]))))
    elif e == "stun":
        if d is not None: p.append(("seconds", num(float(d))))
    elif e in ("push", "pull"):
        if v is not None: p.append(("tiles", str(int(v))))
    elif e == "heal":
        if v is not None: p.append(("amount", str(int(v))))
    elif e == "mark":
        if v is not None: p.append(("energy_reward", str(int(v))))
        if d is not None: p.append(("seconds", num(float(d))))
    elif e == "shield":
        if v is not None: p.append(("bonus_hp", str(int(v))))
        if d is not None: p.append(("seconds", num(float(d))))
    elif e == "move_jukung":
        if v is not None: p.append(("distance", str(int(v))))
    elif e == "summon_raft":
        if v is not None: p.append(("health", str(int(v))))
    elif e == "jamu":
        if v is not None: p.append(("energy", str(int(v))))
        if d is not None: p.append(("seconds", num(float(d))))
    return p


def build_cards():
    if ONLY is None or "units" in ONLY or "cards" in ONLY:
        build_units()
    if ONLY is None or "items" in ONLY or "cards" in ONLY:
        build_items()


def build_units():
    template_scene = None
    for j in DATA["jukung"]:
        ext, props = existing_keep(DIRS["units"] + j["id"] + ".tres", ["unit_scene"])
        if props:
            template_scene = (ext, props)
            break
    for j in DATA["jukung"]:
        path = DIRS["units"] + j["id"] + ".tres"
        keep_ext, keep_props = existing_keep(path, ["texture", "unit_scene", "unit_attack_sfx"])
        if not any(p.startswith("unit_scene") for p in keep_props) and template_scene:
            keep_ext += [e for e in template_scene[0] if e not in keep_ext]
            keep_props += template_scene[1]
        r = Res("CardResource", S["CardResource"], keep_ext)
        r.set("card_name", q(j["name"]))
        r.set("card_id", q(j["id"]))
        r.set("type", str(CARD_TYPE["UNIT"]))
        r.props += [p for p in keep_props if p.startswith("texture")]
        r.set("description", q(j["description"]))
        r.set("shop_price", str(j["price"]))
        r.props += [p for p in keep_props if p.startswith("unit_scene")]
        r.set("unit_max_health", str(j["max_health"]))
        r.set("unit_slot_cost", str(j["slot_cost"]))
        r.set("unit_attack_damage", str(j["damage"]))
        r.set("unit_attack_pattern", q(j["pattern"]))
        r.set("unit_attack_cooldown", num(float(j["cooldown"])))
        r.set("unit_target_mode", str(TARGET_MODE[j["target_mode"]]))
        r.set("unit_projectile", str(PROJECTILE[j["projectile"]]))
        r.props += [p for p in keep_props if p.startswith("unit_attack_sfx")]
        write(path, r)


def build_items():
    for it in DATA["items"]:
        path = DIRS["items"] + it["id"] + ".tres"
        keep_ext, keep_props = existing_keep(path, ["texture", "item_sfx"])
        r = Res("CardResource", S["CardResource"], keep_ext)
        r.set("card_name", q(it["name"]))
        r.set("card_id", q(it["id"]))
        r.set("type", str(CARD_TYPE["ITEM"]))
        r.props += keep_props
        r.set("description", q(it["description"]))
        r.set("energy_cost", str(it["energy_cost"]))
        r.set("shop_price", str(it["price"]))
        r.set("item_target", str(ITEM_TARGET[it["target"]]))
        r.set("item_effect", r.sub(ITEM_EFFECT[it["effect"]][1], item_effect_props(it)))
        write(path, r)


def build_modules():
    for m in DATA["modules"]:
        path = DIRS["modules"] + m["id"] + ".tres"
        keep_ext, keep_props = existing_keep(path, ["texture"])
        r = Res("HouseModuleDefinition", S["HouseModuleDefinition"], keep_ext)
        r.set("module_id", q(m["id"].replace("_", "-")))
        r.set("display_name", q(m["name"]))
        r.set("description", q(m["description"]))
        r.props += keep_props
        r.set("price", str(m["price"]))
        r.set("effect", str(MODULE_EFFECT[m["effect"]]))
        r.set("value", str(m["value"]))
        write(path, r)


def build_events():
    for e in DATA["events"]:
        path = DIRS["events"] + e["id"] + ".tres"
        keep_ext, keep_props = existing_keep(path, ["texture"])
        r = Res("EventResource", S["EventResource"], keep_ext)
        r.set("event_name", q(e["name"]))
        r.set("description", q(e["dialogue"]))
        r.props += keep_props
        options = []
        for o in e["options"]:
            effects = []
            for ef in o["effects"]:
                props = []
                if ef["type"] in ("hp", "scrap"):
                    props.append(("amount", str(ef["amount"])))
                if ef["type"] == "replace_item":
                    props.append(("card", r.ext_ref(res_path(DIRS["items"] + ef["item"] + ".tres"), "Resource")))
                effects.append(r.sub(EVENT_EFFECT[ef["type"]], props))
            options.append(r.sub(S["EventOptionResource"], [
                ("option_text", q(o["label"])),
                ("effects", r.typed_array(S["EventEffect"], effects)),
                ("post_text", q(o["post_text"])),
            ]))
        r.set("options", r.typed_array(S["EventOptionResource"], options))
        write(path, r)


def build_config():
    path = "levels/run/default_run_config.tres"
    text = (ROOT / path).read_text(encoding="utf-8")
    uid = re.search(r'uid="(uid://[^"]+)"', text.splitlines()[0])
    r = Res("RunConfig", S["RunConfig"])

    def refs(dirkey, ids):
        return [r.ext_ref(res_path(DIRS[dirkey] + i + ".tres"), "Resource") for i in ids]

    deck = refs("units", [j["id"] for j in DATA["jukung"] if j["starter"]])
    for it in DATA["items"]:
        deck += refs("items", [it["id"]]) * int(it["starter_count"])
    r.set("starting_deck", r.typed_array(S["CardResource"], deck))
    r.set("starting_hp", "100")
    r.set("stages", r.typed_array(S["CombatStageDefinition"], refs("stages", [s["id"] for s in DATA["stages"]])))
    r.set("item_pool", r.typed_array(S["CardResource"], refs("items", [i["id"] for i in DATA["items"] if i["shop"]])))
    r.set("jukung_pool", r.typed_array(S["CardResource"], refs("units", [j["id"] for j in DATA["jukung"]])))
    r.set("module_pool", r.typed_array(S["HouseModuleDefinition"], refs("modules", [m["id"] for m in DATA["modules"]])))
    r.set("event_pool", r.typed_array(S["EventResource"], refs("events", [e["id"] for e in DATA["events"]])))
    out = r.text()
    if uid:
        out = out.replace("format=3]", f'format=3 uid="{uid.group(1)}"]', 1)
    (ROOT / path).write_text(out, encoding="utf-8")


STEPS = {"trash": build_trash, "stages": build_stages, "cards": build_cards, "units": build_units, "items": build_items,
         "modules": build_modules, "events": build_events, "config": build_config}
for name, fn in STEPS.items():
    if name in ("units", "items") and (ONLY is None or "cards" in ONLY):
        continue
    if (ONLY is None and name not in ("units", "items")) or (ONLY is not None and name in ONLY):
        fn()
        print("built", name)
