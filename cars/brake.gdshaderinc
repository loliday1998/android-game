// Body atlas pixels, before rake. The Classic's painted hubs do not
// coincide with the suspension pivots. Keep the caliper on the upright.
float brake_edge(vec2 p, bool front, bool classic) {
	float radius = classic ? (front ? 67.0 : 62.0) : (front ? 56.0 : 57.0);
	float edge = length(p) - radius;
	if (front) {
		vec2 caliper = classic ? vec2(49.0,-7.0) : vec2(46.0,-5.0);
		vec2 q = p - caliper;
		q.x += q.y*q.y*0.004;
		q.y -= clamp(q.y, -21.0, 21.0);
		edge = min(edge, length(q) - (classic ? 22.0 : 18.0));
	}
	return edge;
}
