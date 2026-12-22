shader_type spatial;
// Anime / cel shading. Pair with outline.gdshader as the material's next_pass.
//
// The light() function runs once per light per pixel. Instead of smooth
// N·L shading we snap it into hard bands, add a crisp specular highlight and
// a rim light - the classic anime look.

// ambient_light_disabled: the sky's smooth ambient light would blur the hard
// bands, so the shadow colour comes only from shadow_tint below.
render_mode ambient_light_disabled;

uniform vec4 albedo : source_color = vec4(0.95, 0.55, 0.45, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.45, 0.7, 1.0); // shadows are tinted, not black
uniform int bands : hint_range(1, 5) = 2;
uniform float band_softness : hint_range(0.0, 0.2) = 0.02;
uniform float specular_size : hint_range(0.0, 1.0) = 0.12;
uniform float specular_strength : hint_range(0.0, 2.0) = 0.6;
uniform float rim_size : hint_range(0.0, 1.0) = 0.25;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.5;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;  // no glossy sky reflections; our highlight is drawn in light()
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Light amount 0..1 including shadows (ATTENUATION is 0 in cast shadows).
	float lit = clamp(ndl, 0.0, 1.0) * ATTENUATION;
	// Quantize into bands with a tiny smoothstep so edges aren't aliased.
	float b = float(bands);
	float stepped = 0.0;
	for (int i = 1; i <= bands; i++) {
		float threshold = (float(i) - 0.5) / b;
		stepped += smoothstep(threshold - band_softness, threshold + band_softness, lit) / b;
	}
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), stepped);
	DIFFUSE_LIGHT += shade * LIGHT_COLOR / PI;

	// Hard-edged Blinn-Phong highlight.
	vec3 h = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, h), 0.0), 64.0);
	SPECULAR_LIGHT += step(1.0 - specular_size * 0.1, spec) * specular_strength * LIGHT_COLOR * ATTENUATION / PI;

	// Rim light on the lit side of the silhouette.
	float rim = 1.0 - dot(NORMAL, VIEW);
	rim = step(1.0 - rim_size, rim) * step(0.0, ndl);
	DIFFUSE_LIGHT += rim * rim_strength * LIGHT_COLOR / PI;
}
