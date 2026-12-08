shader_type canvas_item;
render_mode blend_mix;

uniform int mode = 0;
uniform float time = 0.0;
uniform vec4 tint_a : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 tint_b : source_color = vec4(0.3, 0.5, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (mode == 1) {
		float flick = 0.65 + 0.35 * sin(time * 2.6 + uv.x * 6.0);
		float glow = exp(-length((uv - vec2(0.5, 0.92)) * vec2(0.85, 1.6)) * 1.8);
		col = tint_a.rgb;
		alpha = glow * 0.16 * flick;
	} else if (mode == 2) {
		float w = sin(uv.x * 16.0 + time * 0.6) * sin(uv.y * 11.0 - time * 0.45);
		float caustic = smoothstep(0.15, 0.9, w * 0.5 + 0.5);
		col = tint_a.rgb;
		alpha = caustic * 0.09;
	} else if (mode == 3) {
		float hill = uv.y - 0.78 - 0.045 * sin(uv.x * 5.2 + 0.4) - 0.02 * sin(uv.x * 13.0);
		float dune = smoothstep(0.0, 0.08, hill);
		col = tint_a.rgb * 0.45;
		alpha = dune * 0.42;
	} else if (mode == 4) {
		float bend = sin(uv.x * 2.4 + time * 0.22) * 0.12 + sin(uv.x * 5.0 - time * 0.13) * 0.04;
		float y = uv.y - 0.42 - bend;
		float band = exp(-pow(y / 0.11, 2.0));
		float band2 = exp(-pow((y - 0.1) / 0.07, 2.0));
		col = tint_a.rgb * band + tint_b.rgb * band2;
		alpha = (band * 0.22 + band2 * 0.14);
	} else if (mode == 5) {
		float n1 = exp(-length((uv - vec2(0.32, 0.38)) * vec2(1.3, 1.7)) * 2.6);
		float n2 = exp(-length((uv - vec2(0.72, 0.58)) * vec2(1.5, 1.15)) * 3.1);
		col = tint_a.rgb * n1 + tint_b.rgb * n2;
		alpha = (n1 + n2) * 0.22;
		vec2 grid = uv * vec2(36.0, 64.0);
		vec2 cell = floor(grid);
		vec2 f = fract(grid) - 0.5;
		float h = hash(cell);
		float star = smoothstep(0.08, 0.0, length(f));
		float tw = step(0.965, h) * star * (0.35 + 0.65 * sin(time * 1.7 + h * 30.0));
		col += vec3(1.0) * tw;
		alpha = max(alpha, tw * 0.8);
	}
	COLOR = vec4(col, alpha);
}
