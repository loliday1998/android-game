shader_type canvas_item;
#include "res://cars/brake.gdshaderinc"

uniform vec2 center;
uniform bool front;
uniform bool classic;

void fragment() {
	float edge = brake_edge(UV / TEXTURE_PIXEL_SIZE - center, front, classic);
	COLOR.a *= 1.0 - smoothstep(-1.0, 1.0, edge);
}
