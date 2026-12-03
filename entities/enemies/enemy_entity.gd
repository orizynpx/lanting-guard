class_name EnemyEntity
extends ECSEntity
## Trash. Built from a TrashDefinition; rides the river current and never attacks.

## Sprites are 40x28 with the 24x20 cell at (8, 8), like boulders: drawn 4 px above the cell centre.
const SPRITE_OFFSET := Vector2(0, -4)
const MARK_Y := -14.0
const SHIELD_COLOR := Color(0.35, 0.85, 0.35, 1.0)
## Hama Berlebihan / merged Eceng Gondok: green outline on the sprite while the shield lasts.
const SHIELD_OUTLINE := preload("res://assets/shaders/sprite_outline.gdshader")
## Aliran Deras: short streaks trailing behind fast trash.
const STREAK_COLOR := Color(1, 1, 1, 0.55)
## Shield pips (one per remaining shield HP) sit just above the HP bar.
const PIP_Y := 1.0

static var _shield_material : ShaderMaterial

var definition : TrashDefinition
var _bob : EntityBob
var _fast : bool = false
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
	_update_shield_outline()
	queue_redraw()

func _update_shield_outline() -> void:
	if world == null or entity_id == -1:
		return
	var shielded := world.has_component(entity_id, HyacinthShieldComponent)
	var sprite : Sprite2D = $Sprite2D
	if shielded and sprite.material == null:
		if _shield_material == null:
			_shield_material = ShaderMaterial.new()
			_shield_material.shader = SHIELD_OUTLINE
			_shield_material.set_shader_parameter("outline_color", SHIELD_COLOR)
		sprite.material = _shield_material
	elif not shielded and sprite.material != null:
		sprite.material = null

func _draw() -> void:
	if entity_id == -1 or world == null:
		return
	var shield : HyacinthShieldComponent = world.get_component(entity_id, HyacinthShieldComponent)
	if shield and shield.hp > 0:
		var left := -floorf(shield.hp * 3.0 * 0.5)
		for i in shield.hp:
			draw_rect(Rect2(left + i * 3.0, PIP_Y, 2, 2), SHIELD_COLOR)
	if _fast:
		# Three streaks behind the trash (it drifts left), sliding back and fading in turn.
		for i in 3:
			var t := fmod(_time * 3.0 + i * 0.33, 1.0)
			var y := -6.0 + i * 4.0
			var x := 10.0 + floorf(t * 6.0)
			var color := STREAK_COLOR
			color.a *= 1.0 - t
			draw_rect(Rect2(x, y, 4, 1), color)
	if world.has_component(entity_id, MarkComponent):
		draw_circle(Vector2(0, MARK_Y), 1.5, Color(1, 0.9, 0.2))
