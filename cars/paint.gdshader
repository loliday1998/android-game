shader_type canvas_item;

uniform sampler2D panels : filter_linear_mipmap, repeat_disable;
uniform int paint = 0;
uniform vec4 base : source_color;
uniform float reference = 0.0;
uniform vec2 hubs = vec2(465.0,1659.0);
uniform bool fenders = false;

varying vec3 lighting;
uniform sampler2D vinyl : filter_linear, repeat_disable;
uniform bool has_vinyl = false;
uniform bool kit = false;
uniform vec2 origin_px = vec2(0.0);
uniform vec2 scale_px = vec2(1.0);
varying vec2 body_uv;

void vertex() {
	lighting = COLOR.rgb;
	body_uv = (origin_px + VERTEX * scale_px) / vec2(textureSize(vinyl, 0));
}

void fragment() {
	float coverage = texture(panels, UV).r;
	if (fenders) {
		// Redraw only the painted arch lips in front of the tyres.
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float dx = min(abs(p.x - hubs.x), abs(p.x - hubs.y));
		if (dx > 150.0 || p.y < 395.0 || p.y > 580.0 || coverage < 0.5) {
			discard;
		}
	}
	if (paint != 0 || reference > 0.0) {
		vec3 tex = texture(TEXTURE, UV).rgb;
		float light = dot(tex, vec3(0.299, 0.587, 0.114));
		float mid = reference > 0.0 ? reference : 0.52;
		vec3 finish = base.rgb * pow(min(light / mid, 1.0), 0.73);
		finish = mix(finish, vec3(1.0), pow(max(0.0, (light - mid) / (1.0 - mid)), 1.55));
		COLOR.rgb = mix(COLOR.rgb, finish * lighting, coverage);
	}
	if (has_vinyl) {
		vec3 source = texture(TEXTURE, UV).rgb;
		float luma = dot(source, vec3(0.299,0.587,0.114));
		if (kit) {
			// The supplied kit sheets have cool metal and neutral rubber/mesh.
			coverage = smoothstep(0.028,0.065,source.b-source.r) * smoothstep(0.11,0.19,luma);
		}
		vec4 decal = texture(vinyl,body_uv);
		// SubViewport stores premultiplied RGB. Keep panel creases and clear-coat highlights.
		vec3 ink = decal.rgb * clamp(luma*1.9+0.19,0.25,1.08);
		ink = mix(ink,vec3(decal.a),smoothstep(0.58,1.0,luma)*0.72);
		COLOR.rgb = COLOR.rgb*(1.0-coverage*decal.a) + ink*lighting*coverage;
	}
}
