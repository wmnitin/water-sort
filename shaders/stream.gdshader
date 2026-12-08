shader_type canvas_item;
render_mode blend_mix;

uniform vec2 panel_size = vec2(200.0, 300.0);
uniform vec2 p0 = vec2(0.0);
uniform vec2 p1 = vec2(0.0);
uniform vec2 p2 = vec2(0.0);
uniform vec4 juice : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform float w0 = 16.0;
uniform float w1 = 10.0;
uniform vec2 drop_a = vec2(0.0);
uniform float drop_r = 7.0;

vec2 bezier(float t) {
	vec2 ab = mix(p0, p1, t);
	vec2 bc = mix(p1, p2, t);
	return mix(ab, bc, t);
}

void fragment() {
	vec2 px = UV * panel_size;
	float best_d = 1e9;
	float best_t = 0.0;
	vec2 tanv = vec2(0.0, 1.0);
	vec2 prev = p0;
	for (int i = 1; i <= 36; i++) {
		float t = float(i) / 36.0;
		vec2 q = bezier(t);
		vec2 ab = q - prev;
		float l2 = dot(ab, ab);
		float lt = 0.0;
		if (l2 > 0.0001) {
			lt = clamp(dot(px - prev, ab) / l2, 0.0, 1.0);
		}
		vec2 proj = prev + ab * lt;
		float d = length(px - proj);
		if (d < best_d) {
			best_d = d;
			best_t = (float(i - 1) + lt) / 36.0;
			tanv = ab;
		}
		prev = q;
	}

	float width = mix(w0, w1, best_t);
	width *= 0.94 + 0.06 * sin(best_t * 28.0 + 1.7);
	float edge = smoothstep(width, width * 0.12, best_d);
	vec2 nrm = normalize(vec2(-tanv.y, tanv.x) + vec2(0.0001, 0.0));
	float side = dot(px - bezier(best_t), nrm);

	vec3 col = juice.rgb;
	col *= mix(0.72, 1.05, clamp(0.5 + side / max(width, 1.0), 0.0, 1.0));
	float core = exp(-pow(side / max(width * 0.32, 0.8), 2.0));
	col = mix(col, vec3(1.0), core * 0.62 * edge);

	float alpha = edge * 0.96;

	// Impact ripple where the stream meets the receiving vial.
	vec2 sp = (px - p2) / vec2(max(w0 * 1.7, 18.0), 8.0);
	float se = length(sp);
	float splash = smoothstep(1.15, 0.72, se) * smoothstep(0.15, 0.48, se);
	col = mix(col, mix(juice.rgb, vec3(1.0), 0.55), splash);
	alpha = max(alpha, splash * 0.75);

	float dd = length(px - drop_a);
	float drop = smoothstep(drop_r, drop_r * 0.15, dd);
	if (drop > 0.02) {
		vec3 dcol = mix(juice.rgb * 0.82, vec3(1.0), exp(-length(px - drop_a + vec2(drop_r * 0.28, drop_r * 0.32)) * 0.55));
		col = mix(col, dcol, drop);
		alpha = max(alpha, drop * 0.95);
	}

	if (alpha < 0.012) {
		discard;
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), alpha);
}
