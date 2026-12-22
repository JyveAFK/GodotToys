shader_type canvas_item;
// 2D "hit flash": blends the sprite/polygon towards a solid colour.
// Animate `flash_amount` from 1 to 0 with a Tween when something takes damage.
// Used by: demos/topdown_shooter/enemy.gd

uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// COLOR already holds texture * modulate * vertex colour (Polygon2D colour).
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash_amount);
}
