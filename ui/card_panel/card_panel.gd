class_name CombatCardPanel
extends Control
## The wooden card panel on the left of the combat screen (bg_panel, 80x144 gameplay px, drawn from
## the screen's top-left; the wood itself sits inside the safe area). Two faces:
## - preparation: "Jukung" — Slot Jukung notches + the jukung blueprints
## - combat: "Barang" — the Energi bar + the item queue
## Switching faces slides the panel out to the left and back in with the other face, like pulling
## one card out of a hand and swapping in the other.

const PX := PixelArt.SCALE
const ICON_SLOT : Texture2D = preload("res://assets/sprites/ui/hud/icon_slot_jukung.png")
const ICON_ENERGY : Texture2D = preload("res://assets/sprites/ui/hud/icon_energy.png")
const SLIDE_OUT_SECONDS := 0.18
const SLIDE_IN_SECONDS := 0.24
const TITLES := { CombatPhaseController.Phase.PREPARATION: "Jukung", CombatPhaseController.Phase.COMBAT: "Barang" }
## Right edge of the panel art (gameplay px): HUD elements next to the panel start after it.
const RIGHT_EDGE := 80

@onready var hand_ui : HandUI = %HandUI
@onready var energy_bar : EnergyBar = %EnergyBar
@onready var slot_column : SlotColumn = %SlotColumn
@onready var gauge_icon : TextureRect = %GaugeIcon
@onready var title_label : Label = %TitleLabel

var phase : int = -1
var _slide : Tween

## Shows the face of `phase`. `on_swap` runs when the new face is set up (while the panel is out of
## view, or at once without animation).
func show_phase(new_phase : int, animate : bool, on_swap : Callable = Callable()) -> void:
	if _slide:
		_slide.kill()
	position.x = 0.0
	if not animate or phase == -1:
		phase = new_phase
		_apply_face(on_swap)
		return
	phase = new_phase
	_slide = create_tween().set_ignore_time_scale(true)
	_slide.tween_property(self, "position:x", -size.x, SLIDE_OUT_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slide.tween_callback(_apply_face.bind(on_swap))
	_slide.tween_property(self, "position:x", 0.0, SLIDE_IN_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _apply_face(on_swap : Callable) -> void:
	var combat := phase == CombatPhaseController.Phase.COMBAT
	title_label.text = TITLES.get(phase, "")
	energy_bar.visible = combat
	slot_column.visible = not combat
	gauge_icon.texture = ICON_ENERGY if combat else ICON_SLOT
	Tooltips.hide_tooltip()
	if on_swap.is_valid():
		on_swap.call()
