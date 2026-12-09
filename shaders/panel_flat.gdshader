shader_type canvas_item;
render_mode blend_mix;

// Rounded panel that does not sample the screen. The frosted blur copies the
// whole framebuffer, which is a poor fit for a phone GPU.
uniform vec4 tint : source_color = vec4(0.05, 0.07, 0.12, 0.92);
uniform vec2 panel_size = vec2(400.0, 160.0);
uniform float radius = 36.0;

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
	vec3 col = tint.rgb;
	float sheen = smoothstep(0.42, 0.0, UV.y) * 0.14;
	col = mix(col, vec3(1.0), sheen * smoothstep(0.0, -4.0, dist));
	float border = smoothstep(2.2, 0.4, abs(dist));
	col = mix(col, vec3(1.0), border * 0.45);
	COLOR = vec4(col, aa * 0.94);
}
