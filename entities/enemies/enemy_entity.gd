class_name EnemyEntity
extends ECSEntity
## Trash. Built from a TrashDefinition; rides the river current and never attacks.

## Sprites are 40x28 with the 24x20 cell at (8, 8), like boulders: drawn 4 px above the cell centre.
const SPRITE_OFFSET := Vector2(0, -4)
const MARK_Y := -14.0
const SHIELD_COLOR := Color(0.35, 0.85, 0.35, 1.0)
## Hama Berlebihan / merged Eceng Gondok: the Eceng Gondok sprite floats behind the trash while the
## shield lasts, so the trash looks tangled in it.
const HYACINTH_TEXTURE := preload("res://assets/sprites/trash/EcengGondok.png")
## Aliran Deras: short streaks trailing behind fast trash.
const STREAK_COLOR := Color(1, 1, 1, 0.55)

## Drawn offset from the logical position (item slides and drops), tweened back to zero.
var visual_offset : Vector2 = Vector2.ZERO
var definition : TrashDefinition
var _bob : EntityBob
var _fast : bool = false
var _hyacinth : Sprite2D
## Drawn above the sprite: Lunta net, mud drips, Senter mark.
var _overlay : Node2D
var _was_stunned : bool = false
const NET_COLOR := Color(0.85, 0.78, 0.6, 0.9)
const MUD_COLOR := Color(0.45, 0.3, 0.15, 1.0)
const MARK_COLOR := Color(1, 0.9, 0.2)
var _time : float = 0.0

func setup(ecs_world : ECSWorld, grid : RiverGrid, trash : TrashDefinition, row : int, hp_bonus : int = 0, speed_bonus : float = 0.0) -> void:
	definition = trash
	if trash.texture:
		$Sprite2D.texture = trash.texture
		$Sprite2D.hframes = 1
	# 1 px up or down at random, so a crowd of trash does not float on one line.
	$Sprite2D.offset = SPRITE_OFFSET + Vector2(0, randi_range(-1, 1))
	_bob = EntityBob.new($Sprite2D.offset.y)
	var spawn_cell := Vector2i(grid.cols, row)
	position = grid.cell_to_world(spawn_cell)
	_register(ecs_world)
	var max_hp := trash.max_health + hp_bonus
	world.add_component(entity_id, HealthComponent.new(max_hp, max_hp))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.ENEMY))
	world.add_component(entity_id, GridPositionComponent.new(spawn_cell, spawn_cell + RiverGrid.LEFT))
	world.add_component(entity_id, CurrentFollowerComponent.new(trash.speed_mult + speed_bonus))
	var hp_bar := SegmentHpBar.new()
	add_child(hp_bar)
	hp_bar.setup(world, entity_id, SegmentHpBar.Style.TRASH)
	# Sampah Tebal: the extra HP shows as grey segments at the end of the bar.
	hp_bar.bonus = hp_bonus
	_fast = speed_bonus > 0.0
	for t in trash.traits:
		if t:
			t.apply_to(world, entity_id)
	queue_redraw()

func _process(delta : float) -> void:
	_time += delta
	if _bob:
		$Sprite2D.offset.y = _bob.step(delta)
	_update_hyacinth()
	_update_stun()
	if _overlay == null:
		_overlay = Node2D.new()
		add_child(_overlay)
		_overlay.draw.connect(_draw_overlay)
	_overlay.queue_redraw()
	queue_redraw()

## Lunta: the trash trembles 1 px while caught; the net breaks into bits when it lets go.
func _update_stun() -> void:
	if world == null or entity_id == -1:
		return
	var stunned := world.has_component(entity_id, StunComponent)
	$Sprite2D.offset.x = (1.0 if int(_time * 20.0) % 2 == 0 else -1.0) if stunned else 0.0
	if _was_stunned and not stunned:
		FxParticles.burst(get_parent(), position + SPRITE_OFFSET, NET_COLOR, 6, 24.0)
	_was_stunned = stunned

func _draw_overlay() -> void:
	if world == null or entity_id == -1:
		return
	var center := SPRITE_OFFSET + Vector2(0, $Sprite2D.offset.y - SPRITE_OFFSET.y)
	if world.has_component(entity_id, StunComponent):
		# Net: a 1 px crosshatch over the trash.
		for i in range(-6, 7, 4):
			_overlay.draw_line(center + Vector2(i - 3, -5), center + Vector2(i + 3, 5), NET_COLOR, 1.0, false)
			_overlay.draw_line(center + Vector2(i + 3, -5), center + Vector2(i - 3, 5), NET_COLOR, 1.0, false)
	var speed_delta : SpeedDeltaComponent = world.get_component(entity_id, SpeedDeltaComponent)
	if speed_delta and speed_delta.delta < 0.0:
		# Mud drips falling off a slowed trash.
		for i in 3:
			var t := fmod(_time * 1.5 + i * 0.37, 1.0)
			_overlay.draw_rect(Rect2(Vector2(-4 + i * 4, 3 + floorf(t * 4.0)), Vector2.ONE), MUD_COLOR)
	if world.has_component(entity_id, MarkComponent):
		# Senter mark: pulses so it reads as "destroy me for Energi".
		var r := 1.5 + 0.8 * (0.5 + 0.5 * sin(_time * 8.0))
		_overlay.draw_circle(Vector2(0, MARK_Y), r, MARK_COLOR)

func _update_hyacinth() -> void:
	if world == null or entity_id == -1:
		return
	var shielded := world.has_component(entity_id, HyacinthShieldComponent)
	if shielded and _hyacinth == null:
		_hyacinth = Sprite2D.new()
		_hyacinth.texture = HYACINTH_TEXTURE
		add_child(_hyacinth)
		move_child(_hyacinth, $Sprite2D.get_index()) # drawn behind the trash
	if _hyacinth:
		_hyacinth.visible = shielded
		_hyacinth.offset = $Sprite2D.offset

func _draw() -> void:
	if entity_id == -1 or world == null:
		return
	if _fast:
		# Three streaks behind the trash (it drifts left), sliding back and fading in turn.
		for i in 3:
			var t := fmod(_time * 3.0 + i * 0.33, 1.0)
			var y := -6.0 + i * 4.0
			var x := 10.0 + floorf(t * 6.0)
			var color := STREAK_COLOR
			color.a *= 1.0 - t
			draw_rect(Rect2(x, y, 4, 1), color)
