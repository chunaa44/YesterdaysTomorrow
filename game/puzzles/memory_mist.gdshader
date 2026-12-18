shader_type canvas_item;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	vec2 fade = smoothstep(vec2(0.0), vec2(0.10), edge);
	COLOR.a *= fade.x * fade.y;
}
