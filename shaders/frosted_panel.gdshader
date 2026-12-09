shader_type canvas_item;
render_mode blend_mix;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.10, 0.12, 0.20, 1.0);
uniform vec2 panel_size = vec2(400.0, 160.0);
uniform float radius = 36.0;
uniform float light_ui = 0.0;
uniform float blur_mix = 0.28;
uniform float blur_px = 5.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 px = UV * panel_size;
	vec2 half_s = panel_size * 0.5;
	float r = min(radius, min(half_s.x, half_s.y));
	vec2 q = abs(px - half_s) - (half_s - vec2(r));
	float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float aa = smoothstep(1.25, -0.9, dist);
	if (aa <= 0.001) {
		discard;
	}

	vec2 texel = 1.0 / vec2(textureSize(screen_tex, 0));
	vec3 acc = vec3(0.0);
	float wsum = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			float w = exp(-float(i * i + j * j) * 0.55);
			vec2 o = vec2(float(i), float(j)) * texel * blur_px;
			acc += texture(screen_tex, SCREEN_UV + o).rgb * w;
			wsum += w;
		}
	}
	vec3 blurred = acc / max(wsum, 0.0001);
	vec3 col = mix(tint.rgb, blurred, blur_mix);

	float gn = hash(px) - 0.5;
	col += gn * 0.012;

	float sheen = smoothstep(0.48, 0.0, UV.y) * (0.16 - light_ui * 0.05);
	col = mix(col, vec3(1.0), sheen * smoothstep(0.0, -3.0, dist));

	float border = smoothstep(2.4, 0.35, abs(dist));
	vec3 bcol = mix(vec3(1.0), vec3(0.22, 0.28, 0.36), light_ui);
	col = mix(col, bcol, border * 0.62);

	COLOR = vec4(clamp(col, 0.0, 1.0), aa);
}
