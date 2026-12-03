class_name PixelArt
extends RefCounted
## Helpers for drawing gameplay pixel art in the 1600x720 UI (1 gameplay pixel = SCALE screen pixels).

const SCALE := 5

static var _cropped : Dictionary = {} # Texture2D -> Texture2D

## The texture cut down to its non-transparent pixels (cached per texture).
static func crop(texture : Texture2D) -> Texture2D:
	if texture == null:
		return null
	if _cropped.has(texture):
		return _cropped[texture]
	var result : Texture2D = texture
	var image := texture.get_image()
	if image:
		if image.is_compressed():
			image.decompress()
		var used := image.get_used_rect()
		if used.size.x > 0 and used.size != image.get_size():
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(used)
			result = atlas
	_cropped[texture] = result
	return result

## A TextureRect showing `texture` cropped, at gameplay scale, centred in `box_size` (screen px).
static func make_rect(texture : Texture2D, box_size : Vector2) -> Control:
	var box := Control.new()
	box.custom_minimum_size = box_size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := crop(texture)
	if art == null:
		return box
	var rect := TextureRect.new()
	rect.texture = art
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_size := art.get_size() * SCALE
	rect.size = art_size
	rect.position = ((box_size - art_size) / SCALE / 2.0).floor() * SCALE
	box.add_child(rect)
	return box
