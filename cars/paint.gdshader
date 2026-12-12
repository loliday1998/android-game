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
#include "res://cars/brake.gdshaderinc"
uniform vec4 brake_centers = vec4(0.0);
uniform bool classic = false;
uniform int sheet_mask = 0;

// Sheet masks use original atlas pixels, never the transformed body UV.
// 1 = cool enamel, 2/3 = Classic front/rear with chrome and fastener.
float enamel(vec3 source, vec2 px) {
	float luma = dot(source, vec3(0.299,0.587,0.114));
	float coverage = smoothstep(0.018,0.054,source.b-source.r) * smoothstep(0.105,0.19,luma);
	if (sheet_mask == 2) {
		coverage *= smoothstep(69.0,73.0,px.y);
	} else if (sheet_mask == 3) {
		float line = 85.0 + 14.0*smoothstep(495.0,525.0,px.x) - 8.0*smoothstep(540.0,585.0,px.x);
		coverage *= smoothstep(line-1.0,line+1.0,px.y) * smoothstep(12.0,15.0,distance(px,vec2(305.0,143.0)));
	}
	return coverage;
}
uniform vec2 origin_px = vec2(0.0);
uniform vec2 scale_px = vec2(1.0);
varying vec2 body_uv;

void vertex() {
	lighting = COLOR.rgb;
	body_uv = (origin_px + VERTEX * scale_px) / vec2(textureSize(vinyl, 0));
}

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	if (brake_centers.x > 0.0 && px.y > 490.0) {
		bool front = px.x > 1024.0;
		vec2 center = front ? brake_centers.zw : brake_centers.xy;
		if (brake_edge(px-center,front,classic) < 1.0) { discard; }
	}
	vec3 source = texture(TEXTURE, UV).rgb;
	float coverage = sheet_mask > 0 ? enamel(source,px) : texture(panels, UV).r;
	if (fenders) {
		// Redraw only the painted arch lips in front of the tyres.
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float dx = min(abs(p.x - hubs.x), abs(p.x - hubs.y));
		if (dx > 150.0 || p.y < 395.0 || p.y > 580.0 || coverage < 0.5) {
			discard;
		}
	}
	if (paint != 0 || reference > 0.0) {
		float light = dot(source, vec3(0.299, 0.587, 0.114));
		float mid = reference > 0.0 ? reference : 0.52;
		vec3 finish = base.rgb * pow(min(light / mid, 1.0), 0.73);
		finish = mix(finish, vec3(1.0), pow(max(0.0, (light - mid) / (1.0 - mid)), 1.55));
		COLOR.rgb = mix(COLOR.rgb, finish * lighting, coverage);
	}
	if (has_vinyl) {
		float luma = dot(source, vec3(0.299,0.587,0.114));
		vec4 decal = texture(vinyl,body_uv);
		// SubViewport stores premultiplied RGB. Keep panel creases and clear-coat highlights.
		vec3 ink = decal.rgb * clamp(luma*1.9+0.19,0.25,1.08);
		ink = mix(ink,vec3(decal.a),smoothstep(0.58,1.0,luma)*0.72);
		COLOR.rgb = COLOR.rgb*(1.0-coverage*decal.a) + ink*lighting*coverage;
	}
}
