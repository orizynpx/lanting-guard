shader_type canvas_item;
// Greys out a card (and its children, which use the parent material). While a queued item card
// charges, its bottom `ready_ratio` part is shown in colour, rising as the wait runs out.

uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float ready_ratio : hint_range(0.0, 1.0) = 0.0;
// Card rect in canvas coordinates: top y and height.
uniform float card_top = 0.0;
uniform float card_height = 90.0;
uniform float darken : hint_range(0.0, 1.0) = 0.72;

varying float canvas_y;

void vertex() {
	canvas_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	vec4 c = COLOR;
	float t = clamp((canvas_y - card_top) / card_height, 0.0, 1.0);
	float g = (t >= 1.0 - ready_ratio) ? 0.0 : grey;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l) * darken, g);
	COLOR = c;
}
