extends Control
## Opening story (plays on every new game), Undertale style: a still illustration above, text typed
## out below. Tap / click / accept: finish the line, then go to the next page. "Lewati" skips to the run.

## Typewriter speed and the extra pause after punctuation.
@export var characters_per_second : float = 32.0
@export var punctuation_pause : float = 0.18
@export var page_fade_seconds : float = 0.35
## Scene that starts the run (the map); empty = AppConfig.game_scene_path.
@export_file("*.tscn") var next_scene_path : String = ""

const PAGES : Array[Dictionary] = [
	{ "art": preload("res://assets/sprites/story/intro_1_desa_pisung.png"),
		"text": "Galih adalah pemuda dari Desa Pisung. Dia tinggal di rumah lanting." },
	{ "art": preload("res://assets/sprites/story/intro_2_sampah_datang.png"),
		"text": "Suatu hari, ketika sedang memancing, rumahnya rusak akibat terjangan sampah yang mengapung di sungai." },
	{ "art": preload("res://assets/sprites/story/intro_3_diperbaiki.png"),
		"text": "Rumahnya diperbaiki oleh warga Desa Pisung." },
	{ "art": preload("res://assets/sprites/story/intro_4_berangkat.png"),
		"text": "Berbekal mesin pencetak jukung dari bahan daur ulang, Galih memulai perjalanannya menyusuri sungai untuk menemukan sumber pencemaran." },
]
const FALLBACK_SCENE := "res://levels/map/map_view.tscn"

@onready var page_root : Control = %PageRoot
@onready var art_rect : TextureRect = %ArtRect
@onready var story_label : Label = %StoryLabel
@onready var skip_button : Button = %SkipButton
@onready var tap_catcher : Control = %TapCatcher

var _page : int = -1
var _typing : bool = false
var _shown_chars : float = 0.0
var _pause_left : float = 0.0
var _busy : bool = false ## fading between pages
var _leaving : bool = false

func _ready() -> void:
	skip_button.pressed.connect(_finish)
	tap_catcher.gui_input.connect(_on_tap_gui_input)
	MusicDirector.play_calm()
	page_root.modulate.a = 0.0
	_show_page(0)

func _process(delta : float) -> void:
	if not _typing:
		return
	if _pause_left > 0.0:
		_pause_left -= delta
		return
	var before := int(_shown_chars)
	_shown_chars += characters_per_second * delta
	var total := story_label.get_total_character_count()
	var now := mini(int(_shown_chars), total)
	story_label.visible_characters = now
	if now > before and now < total:
		var last := story_label.text[now - 1] if now - 1 < story_label.text.length() else ""
		if last in [".", ",", "!", "?"]:
			_pause_left = punctuation_pause
	if now >= total:
		_typing = false

func _on_tap_gui_input(event : InputEvent) -> void:
	var pressed : bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		accept_event()
		_advance()

func _unhandled_input(event : InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()

## First press finishes the line being typed; the next one turns the page.
func _advance() -> void:
	if _busy or _leaving:
		return
	if _typing:
		_typing = false
		story_label.visible_characters = -1
		return
	if _page + 1 < PAGES.size():
		_show_page(_page + 1)
	else:
		_finish()

func _show_page(index : int) -> void:
	_busy = true
	if page_root.modulate.a > 0.0:
		var out := create_tween()
		out.tween_property(page_root, "modulate:a", 0.0, page_fade_seconds)
		await out.finished
	_page = index
	art_rect.texture = PAGES[index]["art"]
	story_label.text = PAGES[index]["text"]
	story_label.visible_characters = 0
	_shown_chars = 0.0
	_pause_left = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(page_root, "modulate:a", 1.0, page_fade_seconds)
	await fade_in.finished
	_busy = false
	_typing = true

func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	var path := next_scene_path
	if path.is_empty():
		var configured : Variant = AppConfig.get("game_scene_path")
		path = configured if configured is String and not configured.is_empty() else FALLBACK_SCENE
	SceneLoader.load_scene(path)
