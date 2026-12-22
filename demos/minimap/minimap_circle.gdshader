shader_type canvas_item;
// Cuts a TextureRect into a circle with a soft border - classic round minimap.

uniform vec4 border_color : source_color = vec4(0.9, 0.9, 1.0, 1.0);
uniform float border_width = 0.03;

void fragment() {
	float d = distance(UV, vec2(0.5));
	vec4 tex = texture(TEXTURE, UV);
	float inside = 1.0 - smoothstep(0.5 - border_width, 0.5 - border_width + 0.005, d);
	float border = smoothstep(0.5 - border_width - 0.005, 0.5 - border_width, d) * (1.0 - smoothstep(0.495, 0.5, d));
	COLOR = mix(tex, border_color, border);
	COLOR.a = max(inside, border) * (1.0 - step(0.5, d));
}
