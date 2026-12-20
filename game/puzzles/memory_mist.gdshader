shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 1.0;

varying vec4 room_tint;

void vertex() {
	room_tint = COLOR;
}

void fragment() {
	// Snap only the sample centers to the pixel grid. Filter in premultiplied
	// alpha so the object's transparent border doesn't create a dark halo.
	float block = 1.0 + floor(5.0 * strength);
	vec2 grid = TEXTURE_PIXEL_SIZE * block;
	vec2 center = (floor(UV / grid) + 0.5) * grid;
	vec2 stride_uv = TEXTURE_PIXEL_SIZE * (6.5 * strength);
	vec4 total = vec4(0.0);
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec4 tap = texture(TEXTURE, center + offset * stride_uv);
			float weight = (3.0 - abs(offset.x)) * (3.0 - abs(offset.y));
			total += vec4(tap.rgb * tap.a, tap.a) * weight;
		}
	}
	vec3 rgb = total.rgb / max(total.a, 0.001);
	float gray = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 tint = mix(rgb, vec3(gray), 0.55 * strength);
	COLOR = room_tint * vec4(tint, total.a / 81.0 * (1.0 - 0.24 * strength));
}
