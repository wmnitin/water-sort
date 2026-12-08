shader_type canvas_item;

// Shared splash effects. mode 0 fills a text mask with liquid, mode 1 is a glass lens, mode 2 is a light sweep.
uniform int mode = 0;
uniform sampler2D mask_tex : repeat_disable, filter_linear;
uniform float fill_amount = 0.0;
uniform float time = 0.0;
uniform vec4 liquid : source_color = vec4(0.25, 0.85, 0.82, 1.0);
uniform float sweep = -0.2;
uniform float fade = 1.0;
uniform vec2 lens_center = vec2(0.5, 0.45);
uniform float lens_strength = 0.0;

void fragment() {
	vec4 mask = texture(mask_tex, UV);
	if (mode == 0) {
		float wave = sin(UV.x * 28.0 + time * 5.0) * 0.012 + sin(UV.x * 13.0 - time * 3.0) * 0.008;
		// UV.y is 0 at the top. The liquid line moves upward as fill_amount goes from 0 to 1.
		float line = 1.0 - fill_amount + wave;
		float liquid_here = smoothstep(-0.02, 0.015, UV.y - line);
		float caustic = 0.55 + 0.45 * sin(UV.x * 40.0 + time * 4.0) * sin(UV.y * 26.0 - time * 3.2);
		vec3 col = liquid.rgb * (0.75 + 0.45 * caustic);
		col += vec3(0.35, 0.55, 0.5) * pow(caustic, 3.0) * liquid_here;
		float glow = smoothstep(0.08, 0.0, abs(UV.y - line)) * liquid_here;
		col += vec3(0.7, 1.0, 0.95) * glow;
		COLOR = vec4(col, mask.a * liquid_here * fade);
	} else if (mode == 1) {
		vec2 p = UV - lens_center;
		float r = length(p);
		float lens = smoothstep(0.55, 0.05, r);
		vec2 offset = p * lens_strength * lens * 0.18;
		vec4 bent = texture(mask_tex, UV + offset);
		float edge = smoothstep(0.42, 0.5, r) * smoothstep(0.62, 0.48, r);
		vec3 col = bent.rgb + vec3(0.55, 0.75, 0.9) * edge * lens_strength;
		COLOR = vec4(col, bent.a * fade);
	} else if (mode == 3) {
		float shade = mix(0.72, 1.0, 1.0 - UV.y);
		vec3 col = vec3(0.62, 0.96, 0.93) * shade;
		col = mix(col, vec3(1.0, 1.0, 1.0), smoothstep(0.46, 0.05, UV.y) * 0.55);
		float band = smoothstep(sweep - 0.04, sweep, UV.x) * smoothstep(sweep + 0.1, sweep, UV.x);
		col += vec3(0.85, 0.97, 1.0) * band;
		COLOR = vec4(col, mask.a * fade);
	} else {
		float band = smoothstep(sweep - 0.08, sweep, UV.x) * smoothstep(sweep + 0.08, sweep, UV.x);
		vec3 col = mask.rgb + vec3(0.85, 0.92, 1.0) * band * 1.4;
		COLOR = vec4(col, max(mask.a, band * 0.35) * fade);
	}
}
