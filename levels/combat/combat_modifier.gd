class_name CombatModifier
extends RefCounted
## Combat modifiers of Pencemaran Besar (sheet "Mod. Pertarungan").

enum Kind { NONE, SAMPAH_TEBAL, ALIRAN_DERAS, LEBIH_BANYAK_ARUS, SUNGAI_SEMPIT, HAMA_BERLEBIHAN }

const LABELS := {
	Kind.NONE: "",
	Kind.SAMPAH_TEBAL: "Sampah Tebal",
	Kind.ALIRAN_DERAS: "Aliran Deras",
	Kind.LEBIH_BANYAK_ARUS: "Lebih Banyak Arus",
	Kind.SUNGAI_SEMPIT: "Sungai Sempit",
	Kind.HAMA_BERLEBIHAN: "Hama Berlebihan",
}

const DESCRIPTIONS := {
	Kind.NONE: "",
	Kind.SAMPAH_TEBAL: "Semua sampah punya +2 HP (ruas HP abu-abu di ujung bar).",
	Kind.ALIRAN_DERAS: "Arus lebih deras: semua sampah hanyut lebih cepat (ada garis arus di belakangnya).",
	Kind.LEBIH_BANYAK_ARUS: "Ada satu jalur arus tambahan yang membawa sampah (arus berwarna oranye).",
	Kind.SUNGAI_SEMPIT: "Sungai menyempit: 2 baris lebih sedikit untuk menempatkan jukung.",
	Kind.HAMA_BERLEBIHAN: "Setiap sampah ke-3 terbungkus perisai eceng gondok (terlihat terjerat eceng gondok; titik hijau = sisa perisai).",
}

## 12x12 icons. Sungai Sempit has no icon yet: it shows its name only.
const ICONS := {
	Kind.SAMPAH_TEBAL: preload("res://assets/sprites/maps/node_modifier/SampahTebal.png"),
	Kind.ALIRAN_DERAS: preload("res://assets/sprites/maps/node_modifier/AliranDeras.png"),
	Kind.LEBIH_BANYAK_ARUS: preload("res://assets/sprites/maps/node_modifier/LebihBanyakArus.png"),
	Kind.HAMA_BERLEBIHAN: preload("res://assets/sprites/maps/node_modifier/HamaBerlebihan.png"),
}

static func icon(kind : int) -> Texture2D:
	return ICONS.get(kind)

## Every kind a Pencemaran Besar can roll.
static func rollable() -> Array[int]:
	return [Kind.SAMPAH_TEBAL, Kind.ALIRAN_DERAS, Kind.LEBIH_BANYAK_ARUS, Kind.SUNGAI_SEMPIT, Kind.HAMA_BERLEBIHAN]
