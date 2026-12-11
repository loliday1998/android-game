shader_type canvas_item;

uniform sampler2D panels : filter_linear_mipmap, repeat_disable;
uniform int paint = 0;
uniform bool fenders = false;

void fragment() {
	float coverage = texture(panels, UV).r;
	if (fenders) {
		// Redraw only the painted arch lips in front of the tyres.
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float dx = min(abs(p.x - 465.0), abs(p.x - 1659.0));
		if (dx > 150.0 || p.y < 395.0 || p.y > 580.0 || coverage < 0.5) {
			discard;
		}
	}
	if (paint != 0) {
		float light = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		float value = 1.0 - pow(1.0 - light, 3.2);
		vec3 finish = vec3(value);
		if (paint == 1) {
			finish *= vec3(1.0, 0.095, 0.12);
			finish += vec3(0.0, 0.88, 0.85) * smoothstep(0.43, 0.92, light);
		}
		COLOR.rgb = mix(COLOR.rgb, finish, coverage);
	}
}
