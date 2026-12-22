shader_type spatial;
// Dissolve: discard pixels whose noise value is below `amount`, with a glowing
// burn edge just above the cut-off. Drive `amount` 0 -> 1 from script/Tween.

uniform vec4 albedo : source_color = vec4(0.8, 0.8, 0.85, 1.0);
uniform sampler2D noise_tex : hint_default_white;  // assign a NoiseTexture2D
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_width : hint_range(0.0, 0.2) = 0.05;
uniform vec4 edge_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);

void fragment() {
	float n = texture(noise_tex, UV).r;
	if (n < amount) {
		discard;
	}
	ALBEDO = albedo.rgb;
	// 1 right at the cut line, fading to 0 over edge_width.
	float edge = 1.0 - smoothstep(amount, amount + edge_width, n);
	EMISSION = edge_color.rgb * edge * 4.0 * step(0.001, amount);
}
