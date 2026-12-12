shader_type canvas_item;

// Preview the original kit in the lighter blue of the trial body.
// Keep the original mask, shadows, highlights and unpainted trim.
uniform sampler2D panels : filter_linear_mipmap, repeat_disable;
uniform float base_luma = 0.27;

void fragment() {
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	vec3 base = vec3(0.34, 0.51, 0.72);
	vec3 blue = base * min(luma / base_luma, 1.0);
	blue += (1.0 - base) * max(0.0, (luma - base_luma) / (1.0 - base_luma));
	COLOR.rgb = mix(COLOR.rgb, blue, texture(panels, UV).r);
}
