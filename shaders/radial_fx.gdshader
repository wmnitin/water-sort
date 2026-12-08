shader_type canvas_item;
render_mode blend_mix;

uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float strength = 0.4;
uniform vec2 stretch = vec2(1.0, 2.4);
uniform vec2 focus = vec2(0.5, 0.42);

void fragment() {
	vec2 p = (UV - focus) * stretch;
	float d = length(p);
	float a = smoothstep(0.52, 0.02, d) * strength;
	COLOR = vec4(tint.rgb, a * tint.a);
}
