shader_type canvas_item;
// 1 px outline around the opaque pixels of a sprite (pixel art: no smoothing).
// Used on trash: green = Eceng Gondok shield (Hama Berlebihan).

uniform vec4 outline_color : source_color = vec4(0.35, 0.85, 0.35, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) {
		vec2 p = TEXTURE_PIXEL_SIZE;
		float around = texture(TEXTURE, UV + vec2(p.x, 0.0)).a
			+ texture(TEXTURE, UV - vec2(p.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, p.y)).a
			+ texture(TEXTURE, UV - vec2(0.0, p.y)).a;
		if (around > 0.5) {
			COLOR = outline_color;
		}
	}
}
