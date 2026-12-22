shader_type spatial;
// Anime outline, "inverted hull" method.
//
// Used as the next_pass of a mesh's main material: the mesh is drawn a second
// time, pushed out along its normals, with FRONT faces culled - so only the
// back of the slightly bigger shell shows, as a line around the silhouette
// (and at creases).
//
//   var mat := ShaderMaterial.new(); mat.shader = preload("toon.gdshader")
//   var outline := ShaderMaterial.new(); outline.shader = preload("outline.gdshader")
//   mat.next_pass = outline
//
// Notes:
//  * Needs smooth normals. Meshes with hard edges (a cube) split at the corners;
//    for those, bake smoothed normals into a vertex colour / UV2 channel or use
//    a screen-space (post-process) outline instead.
//  * screen_space_width keeps lines the same pixel width at any distance.

render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(0.08, 0.05, 0.1, 1.0);
uniform bool screen_space_width = true;
uniform float width_pixels : hint_range(0.0, 20.0) = 3.0;   // when screen_space_width
uniform float width_world : hint_range(0.0, 0.2) = 0.03;    // otherwise, in metres

void vertex() {
	if (screen_space_width) {
		vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
		vec3 view_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
		vec2 dir = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
		if (length(dir) > 0.0001) {
			dir = normalize(dir);
			// Offset in clip space; multiplying by w undoes the perspective divide.
			clip.xy += dir * width_pixels * 2.0 / VIEWPORT_SIZE * clip.w;
		}
		POSITION = clip;
	} else {
		VERTEX += NORMAL * width_world;
	}
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
