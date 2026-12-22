shader_type spatial;
// Fake interior ("interior mapping"): put this on a flat QuadMesh window and
// it looks like there are 3D rooms behind the glass - with correct parallax -
// without any extra geometry.
//
// How it works: for each pixel we cast a ray from the camera through the
// window into an imaginary box (the room) behind it, find which wall/floor/
// ceiling the ray hits first, and colour the pixel as that surface. All maths
// is in the quad's object space, so the window can be moved/rotated freely.
//
// Setup: QuadMesh (faces +Z by default). Set window_size to the QuadMesh size
// (the demo does this from script). rooms > 1 tiles several rooms (a facade).
// Avoid non-uniform scale on the MeshInstance3D; resize the QuadMesh instead.
//
// Everything is procedural here. For real art, replace the pattern functions
// with texture lookups (one texture per surface, or a cubemap per room).

render_mode unshaded, cull_back;

uniform vec2 window_size = vec2(2.0, 2.0);   // metres, = QuadMesh.size
uniform vec2 rooms = vec2(1.0, 1.0);          // rooms across / up
uniform float room_depth = 3.0;               // metres into the building
uniform float lights_on : hint_range(0.0, 1.0) = 0.7;  // fraction of rooms lit
uniform float seed = 0.0;
uniform float frame_width = 0.06;             // metres
uniform vec4 frame_color : source_color = vec4(0.92, 0.9, 0.85, 1.0);
uniform vec4 glass_tint : source_color = vec4(0.55, 0.7, 0.8, 1.0);
uniform float glass_reflection : hint_range(0.0, 1.0) = 0.35;

varying vec3 obj_pos;
varying vec3 obj_cam;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

void vertex() {
	obj_pos = VERTEX;
	// Camera position in the quad's object space.
	obj_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

vec3 wallpaper(vec2 uv, vec3 base, float pattern) {
	float stripes = step(0.5, fract(uv.x * 3.0));
	float dots = step(0.82, fract(uv.x * 6.0)) * step(0.82, fract(uv.y * 6.0));
	float p = mix(stripes, dots, step(0.5, pattern));
	return base * mix(1.0, 0.86, p);
}

void fragment() {
	vec3 dir = normalize(obj_pos - obj_cam);
	vec2 room_size = window_size / rooms;
	vec2 cell_f = (obj_pos.xy / window_size + 0.5) * rooms;
	vec2 cell = floor(cell_f);
	vec2 local = (fract(cell_f) - 0.5) * room_size;   // position in this room's window
	vec3 half_size = vec3(room_size * 0.5, room_depth);

	// --- ray / box: distance to the wall the ray is heading towards on each axis
	vec3 p = vec3(local, 0.0);
	float tx = ((dir.x > 0.0 ? half_size.x : -half_size.x) - p.x) / dir.x;
	float ty = ((dir.y > 0.0 ? half_size.y : -half_size.y) - p.y) / dir.y;
	float tz = (-room_depth - p.z) / min(dir.z, -0.0001);  // back wall
	float t = min(min(tx, ty), tz);
	vec3 hit = p + dir * t;

	// --- per-room variation
	float h1 = hash(cell);
	float h2 = hash(cell + 7.7);
	float h3 = hash(cell + 3.1);
	vec3 wall = mix(vec3(0.85, 0.78, 0.65), vec3(0.6, 0.75, 0.85), h1);
	wall = mix(wall, vec3(0.8, 0.6, 0.6), step(0.7, h3) * 0.6);
	vec3 col;
	if (t == tz) {
		// Back wall: wallpaper + a picture frame + a door on some rooms.
		vec2 uv = hit.xy;
		col = wallpaper(uv, wall, h2);
		vec2 pic = abs(uv - vec2(-room_size.x * 0.15, room_size.y * 0.1)) - vec2(0.25, 0.18);
		if (max(pic.x, pic.y) < 0.0) col = mix(vec3(0.2, 0.35, 0.3), vec3(0.85, 0.6, 0.3), step(0.0, uv.y - room_size.y * 0.1));
		if (max(pic.x, pic.y) < 0.0 && max(pic.x, pic.y) > -0.03) col = vec3(0.3, 0.2, 0.1);
		vec2 door = abs(uv - vec2(room_size.x * 0.25, -half_size.y + 0.9)) - vec2(0.4, 0.9);
		if (h3 > 0.4 && max(door.x, door.y) < 0.0) col = vec3(0.45, 0.3, 0.2);
	} else if (t == tx) {
		col = wallpaper(vec2(hit.z, hit.y), wall * 0.92, h2);  // side walls a bit darker
	} else if (dir.y < 0.0) {
		// Floor: wooden planks.
		float plank = fract(hit.z * 2.5);
		float seam = step(0.94, plank);
		vec3 wood = mix(vec3(0.45, 0.3, 0.18), vec3(0.55, 0.38, 0.22), hash(vec2(floor(hit.z * 2.5), cell.x)));
		col = wood * (1.0 - seam * 0.5);
		// Rug in the middle of some rooms.
		vec2 rug = abs(hit.xz - vec2(0.0, -room_depth * 0.5)) - vec2(room_size.x * 0.25, room_depth * 0.2);
		if (h2 > 0.5 && max(rug.x, rug.y) < 0.0) col = mix(vec3(0.6, 0.15, 0.15), vec3(0.2, 0.25, 0.55), h1);
	} else {
		// Ceiling with a lamp.
		col = vec3(0.92);
		float lamp = 1.0 - smoothstep(0.0, 0.25, length(hit.xz - vec2(0.0, -room_depth * 0.5)));
		col = mix(col, vec3(1.0, 0.95, 0.8) * 1.5, lamp);
	}

	// --- lighting: lit rooms are warm and bright, dark rooms dim and blue
	float lit = step(h1 * 0.7 + h2 * 0.3, lights_on);
	float depth01 = clamp(-hit.z / room_depth, 0.0, 1.0);
	vec3 light = lit > 0.5 ? vec3(1.05, 0.95, 0.8) * mix(1.0, 0.65, depth01)
	                       : vec3(0.12, 0.14, 0.22) * mix(1.0, 0.5, depth01);
	col *= light;

	// --- glass: tint + fake reflection that grows at grazing angles (fresnel)
	float fresnel = pow(1.0 - abs(dir.z), 3.0);
	col = mix(col, glass_tint.rgb, glass_reflection * (0.25 + 0.75 * fresnel));

	// --- window frame and a cross bar
	vec2 edge = half_size.xy - abs(local);
	float frame = step(min(edge.x, edge.y), frame_width);
	frame = max(frame, step(abs(local.x), frame_width * 0.4));
	frame = max(frame, step(abs(local.y - room_size.y * 0.15), frame_width * 0.4));
	ALBEDO = mix(col, frame_color.rgb, frame);
}
