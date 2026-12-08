shader_type canvas_item;
render_mode blend_mix;

uniform vec4 top_col : source_color = vec4(0.08, 0.07, 0.16, 1.0);
uniform vec4 mid_col : source_color = vec4(0.11, 0.16, 0.29, 1.0);
uniform vec4 bot_col : source_color = vec4(0.07, 0.14, 0.20, 1.0);
uniform vec4 orb_a : source_color = vec4(0.48, 0.31, 0.75, 0.55);
uniform vec4 orb_b : source_color = vec4(0.10, 0.60, 0.54, 0.40);
uniform vec4 orb_c : source_color = vec4(0.77, 0.50, 0.23, 0.22);
uniform vec2 orb_a_pos = vec2(0.12, 0.16);
uniform vec2 orb_b_pos = vec2(0.90, 0.74);
uniform vec2 orb_c_pos = vec2(0.48, 1.02);
uniform float spot_strength = 0.07;
uniform float vignette = 0.28;
uniform float orb_mix = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float orb(vec2 uv, vec2 c, float k) {
	vec2 d = uv - c;
	d.x *= 0.82;
	return exp(-dot(d, d) * k);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_col.rgb, mid_col.rgb, smoothstep(0.0, 0.58, uv.y));
	col = mix(col, bot_col.rgb, smoothstep(0.42, 1.0, uv.y));

	float ma = orb(uv, orb_a_pos, 3.2) * orb_a.a;
	float mb = orb(uv, orb_b_pos, 2.6) * orb_b.a;
	float mc = orb(uv, orb_c_pos, 2.1) * orb_c.a;
	if (orb_mix > 0.5) {
		col = mix(col, orb_a.rgb, clamp(ma, 0.0, 0.62));
		col = mix(col, orb_b.rgb, clamp(mb, 0.0, 0.55));
		col = mix(col, orb_c.rgb, clamp(mc, 0.0, 0.5));
	} else {
		col += orb_a.rgb * ma;
		col += orb_b.rgb * mb;
		col += orb_c.rgb * mc;
	}

	// Soft bokeh, kept faint so tubes stay the subject.
	float b1 = smoothstep(0.16, 0.10, length(uv - vec2(0.18, 0.62))) * smoothstep(0.05, 0.09, length(uv - vec2(0.18, 0.62)));
	float b2 = smoothstep(0.10, 0.06, length(uv - vec2(0.78, 0.28))) * smoothstep(0.03, 0.055, length(uv - vec2(0.78, 0.28)));
	float b3 = smoothstep(0.13, 0.08, length(uv - vec2(0.62, 0.88))) * smoothstep(0.04, 0.07, length(uv - vec2(0.62, 0.88)));
	float bokeh_gain = orb_mix > 0.5 ? 0.012 : 0.04;
	col += vec3(1.0) * (b1 + b2 + b3) * bokeh_gain;

	float spot = exp(-length((uv - vec2(0.5, 0.48)) * vec2(1.15, 0.9)) * 2.4);
	col += vec3(1.0) * spot * spot_strength * (orb_mix > 0.5 ? 0.25 : 1.0);

	float vig = smoothstep(1.05, 0.28, length((uv - vec2(0.5, 0.48)) * vec2(0.78, 1.05)));
	col *= mix(1.0 - vignette, 1.0, vig);

	float n = hash(floor(uv * vec2(1080.0, 1920.0))) - 0.5;
	col += n * 0.018;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
