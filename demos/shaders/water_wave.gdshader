shader_type spatial;
// Vertex-displaced water: sums a few sine waves in vertex(), recomputes the
// normal from their derivatives, and tints by depth-ish height in fragment().
// Use on a PlaneMesh with plenty of subdivisions.

uniform vec4 shallow : source_color = vec4(0.2, 0.6, 0.75, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.15, 0.35, 1.0);
uniform float wave_height : hint_range(0.0, 2.0) = 0.4;
uniform float wave_speed = 1.0;
uniform vec2 wave_dir_a = vec2(1.0, 0.3);
uniform vec2 wave_dir_b = vec2(-0.4, 1.0);

varying float height;

float wave(vec2 p, vec2 dir, float freq, float t) {
	return sin(dot(normalize(dir), p) * freq + t);
}

void vertex() {
	float t = TIME * wave_speed;
	vec2 p = VERTEX.xz;
	float h = wave(p, wave_dir_a, 0.6, t) + 0.5 * wave(p, wave_dir_b, 1.3, t * 1.3);
	VERTEX.y += h * wave_height;
	height = h;
	// Finite-difference normal so lighting follows the waves.
	float e = 0.1;
	float hx = wave(p + vec2(e, 0.0), wave_dir_a, 0.6, t) + 0.5 * wave(p + vec2(e, 0.0), wave_dir_b, 1.3, t * 1.3);
	float hz = wave(p + vec2(0.0, e), wave_dir_a, 0.6, t) + 0.5 * wave(p + vec2(0.0, e), wave_dir_b, 1.3, t * 1.3);
	NORMAL = normalize(vec3((h - hx) * wave_height / e, 1.0, (h - hz) * wave_height / e));
}

void fragment() {
	ALBEDO = mix(deep.rgb, shallow.rgb, clamp(height * 0.5 + 0.5, 0.0, 1.0));
	ROUGHNESS = 0.05;
	METALLIC = 0.1;
	SPECULAR = 0.8;
}
