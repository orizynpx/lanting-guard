extends StoryStage
## Dermaga (Amang Ono), free: repair the house (30% of max HP) OR overclock (+2 Slot Jukung next
## combat) OR just leave. Each choice ends the visit with Amang Ono's reply.

const REPAIR_RATIO : float = 0.3
const OVERCLOCK_SLOTS : int = 2

@export var art : Texture2D
@export_multiline var dialogue : String = "\"Rumahmu butuh perbaikan? Atau mesin cetaknya mau di-overclock?\" ujar Amang Ono, tukang jukung yang juga berasal dari Desa Pisung.\n\n\"Gratis, kok. Aman.\""
@export_multiline var repair_reply : String = "Amang Ono menambal dinding rumahmu dengan papan bekas. \"Nah, kokoh lagi. Jangan ditabrakkan ke kayu hanyut, ya.\""
@export_multiline var overclock_reply : String = "Amang Ono mengutak-atik mesin cetak sampai mendengung keras. \"Pertarungan berikutnya, mesinmu bisa mencetak lebih banyak jukung. Sekali saja, lho.\""
@export_multiline var leave_reply : String = "\"Ya sudah, hati-hati di jalan, Lih!\" Amang Ono melambai dari dermaga."

func _ready() -> void:
	super._ready()
	title_label.text = "Dermaga"
	description_label.text = dialogue
	set_art(art)
	var full := RunManager.get_hp() >= RunManager.get_max_hp()
	add_option("Perbaiki rumah (+%d HP)" % _repair_amount(), _on_repair, full,
		"HP rumah sudah penuh." if full else "")
	add_option("Overclocking (+%d Slot Jukung di pertarungan berikutnya)" % OVERCLOCK_SLOTS, _on_overclock)
	add_option("Pergi saja", func() -> void: finish(leave_reply))

func _repair_amount() -> int:
	return maxi(1, int(round(RunManager.get_max_hp() * REPAIR_RATIO)))

func _on_repair() -> void:
	RunManager.heal(_repair_amount())
	finish(repair_reply)

func _on_overclock() -> void:
	RunManager.add_next_combat_bonus_slots(OVERCLOCK_SLOTS)
	finish(overclock_reply)
