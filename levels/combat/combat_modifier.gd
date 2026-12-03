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
	Kind.SAMPAH_TEBAL: "HP sampah +2",
	Kind.ALIRAN_DERAS: "Kecepatan sampah +0,6",
	Kind.LEBIH_BANYAK_ARUS: "+1 arus",
	Kind.SUNGAI_SEMPIT: "Ukuran sungai berkurang 2 baris",
	Kind.HAMA_BERLEBIHAN: "Sebagian sampah terjerat eceng gondok",
}

## Every kind a Pencemaran Besar can roll.
static func rollable() -> Array[int]:
	return [Kind.SAMPAH_TEBAL, Kind.ALIRAN_DERAS, Kind.LEBIH_BANYAK_ARUS, Kind.SUNGAI_SEMPIT, Kind.HAMA_BERLEBIHAN]
