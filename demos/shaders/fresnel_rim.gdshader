shader_type spatial;
// Fresnel rim light: brighter where the surface turns away from the camera.
// Great for selection highlights, shields, ghosts.

uniform vec4 base_color : source_color = vec4(0.1, 0.15, 0.3, 1.0);
uniform vec4 rim_color : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 5.0) = 2.0;

void fragment() {
	// NORMAL and VIEW are both in view space; dot = 1 facing us, 0 at the edge.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = base_color.rgb;
	EMISSION = rim_color.rgb * fresnel * rim_strength;
}
