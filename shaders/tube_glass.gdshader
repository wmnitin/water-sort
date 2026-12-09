shader_type canvas_item;
render_mode blend_mix;

uniform vec2 u_size = vec2(200.0, 520.0);
uniform float u_cx = 100.0;
uniform float u_R = 80.0;
uniform float u_wall = 16.0;
uniform float u_bottom = 430.0;
uniform float u_top = 28.0;
uniform vec2 grav = vec2(0.0, 1.0);
uniform float g_min = 0.0;
uniform float g_max = 1.0;
uniform vec4 color0 : source_color = vec4(1.0, 0.3, 0.3, 1.0);
uniform vec4 color1 : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 color2 : source_color = vec4(0.2, 0.8, 0.45, 1.0);
uniform vec4 color3 : source_color = vec4(1.0, 0.8, 0.25, 1.0);
uniform vec4 amounts = vec4(0.25, 0.25, 0.25, 0.25);
uniform vec4 pattern_ids = vec4(0.0, 1.0, 2.0, 3.0);
uniform int count = 4;
uniform int patterns_on = 0;
uniform float liquid_alpha = 0.94;
uniform float backdrop = 0.0;
uniform float complete = 0.0;
uniform vec2 light_dir = vec2(-0.55, -0.75);
uniform float bubble_on = 0.0;
uniform vec2 bubble_px = vec2(0.0);
uniform float bubble_r = 6.0;
uniform float rain_drops = 0.0;
uniform float rain_time = 0.0;

float sd_tube(vec2 px, float rad, float top_cut) {
	vec2 d = px - vec2(u_cx, u_bottom);
	float sd = d.y <= 0.0 ? abs(d.x) - rad : length(d) - rad;
	return max(sd, top_cut - px.y);
}

float pat(vec2 p, float id) {
	if (id < 0.5) {
		return smoothstep(1.7, 0.35, abs(fract(p.x / 18.0) - 0.5) * 18.0);
	} else if (id < 1.5) {
		vec2 c = fract(p / 16.5) - 0.5;
		return smoothstep(0.20, 0.06, length(c));
	} else if (id < 2.5) {
		return smoothstep(1.5, 0.3, abs(fract(p.y / 16.0) - 0.5) * 16.0);
	} else if (id < 3.5) {
		float d = abs(fract((p.x + p.y) / 18.0) - 0.5);
		return smoothstep(0.09, 0.02, d);
	} else if (id < 4.5) {
		float w = p.y + sin(p.x * 0.16) * 5.5;
		return smoothstep(1.5, 0.3, abs(fract(w / 15.0) - 0.5) * 15.0);
	} else if (id < 5.5) {
		float r = length(fract(p / 26.0) - 0.5);
		return smoothstep(0.07, 0.02, abs(r - 0.28));
	} else if (id < 6.5) {
		float a = smoothstep(1.4, 0.25, abs(fract(p.x / 18.0) - 0.5) * 18.0);
		float b = smoothstep(1.4, 0.25, abs(fract(p.y / 18.0) - 0.5) * 18.0);
		return max(a, b) * 0.85;
	} else if (id < 7.5) {
		float z = abs(fract(p.x / 16.0) - 0.5) * 16.0;
		return smoothstep(1.45, 0.3, abs(fract((p.y + z) / 14.0) - 0.5) * 14.0);
	} else if (id < 8.5) {
		return smoothstep(2.2, 0.4, abs(fract(p.x / 14.0) - 0.5) * 14.0);
	} else if (id < 9.5) {
		vec2 q = abs(fract(p / 18.0) - 0.5);
		return smoothstep(0.22, 0.08, q.x + q.y);
	} else if (id < 10.5) {
		vec2 c = fract(p / 9.0) - 0.5;
		return smoothstep(0.22, 0.05, length(c));
	}
	return smoothstep(1.3, 0.25, abs(fract(p.y / 11.0) - 0.5) * 11.0) * smoothstep(0.35, 0.15, abs(fract(p.x / 22.0) - 0.5));
}

void fragment() {
	vec2 px = UV * u_size;
	float rin = max(u_R - u_wall, 2.0);
	float sd_o = sd_tube(px, u_R, u_top);
	float sd_i = sd_tube(px, rin, u_top + u_wall * 0.40);

	float inside_outer = 1.0 - smoothstep(-0.7, 0.9, sd_o);
	float inside_inner = 1.0 - smoothstep(-0.6, 0.8, sd_i);

	float g = dot(px, grav);
	float span = max(g_max - g_min, 0.001);
	float n0 = g_max - amounts.x * span;
	float n1 = n0 - amounts.y * span;
	float n2 = n1 - amounts.z * span;
	float n3 = n2 - amounts.w * span;
	float surface = g_max;
	if (count > 0) {
		surface = n0;
	}
	if (count > 1) {
		surface = n1;
	}
	if (count > 2) {
		surface = n2;
	}
	if (count > 3) {
		surface = n3;
	}

	vec2 across_axis = vec2(-grav.y, grav.x);
	float across = dot(px - vec2(u_cx, u_top), across_axis);
	float nx = clamp(across / max(rin * 0.96, 1.0), -1.0, 1.0);
	float dome = max(6.0, u_R * 0.12) * (1.0 - nx * nx);
	float surface_d = surface - dome;

	int li = -1;
	vec3 lcol = vec3(1.0);
	float layer_t = 1.0;
	float pid = 0.0;
	float seam = 0.0;
	float seam_w = max(2.0, u_R * 0.028);

	if (count > 0 && g <= g_max + 0.4 && g > n0 && g >= surface_d) {
		li = 0;
		lcol = color0.rgb;
		pid = pattern_ids.x;
		layer_t = clamp((g_max - g) / max(g_max - n0, 0.001), 0.0, 1.0);
	}
	if (count > 1 && g <= n0 && g > n1 && g >= surface_d) {
		li = 1;
		lcol = color1.rgb;
		pid = pattern_ids.y;
		layer_t = clamp((n0 - g) / max(n0 - n1, 0.001), 0.0, 1.0);
	}
	if (count > 2 && g <= n1 && g > n2 && g >= surface_d) {
		li = 2;
		lcol = color2.rgb;
		pid = pattern_ids.z;
		layer_t = clamp((n1 - g) / max(n1 - n2, 0.001), 0.0, 1.0);
	}
	if (count > 3 && g <= n2 && g > n3 && g >= surface_d) {
		li = 3;
		lcol = color3.rgb;
		pid = pattern_ids.w;
		layer_t = clamp((n2 - g) / max(n2 - n3, 0.001), 0.0, 1.0);
	}

	if (count > 1 && length(color0.rgb - color1.rgb) > 0.06) {
		seam = max(seam, smoothstep(seam_w, 0.3, abs(g - n0)));
	}
	if (count > 2 && length(color1.rgb - color2.rgb) > 0.06) {
		seam = max(seam, smoothstep(seam_w, 0.3, abs(g - n1)));
	}
	if (count > 3 && length(color2.rgb - color3.rgb) > 0.06) {
		seam = max(seam, smoothstep(seam_w, 0.3, abs(g - n2)));
	}

	vec3 rgb = vec3(0.0);
	float alpha = 0.0;

	if (inside_inner > 0.01 && li >= 0) {
		lcol *= mix(0.58, 1.14, layer_t);
		if (patterns_on == 1) {
			lcol *= mix(1.0, 0.55, pat(px, pid));
		}
		lcol *= mix(1.0, 0.68, seam);
		float depth = g - surface_d;
		float shine = exp(-pow((depth - max(2.4, u_R * 0.03)) / max(2.2, u_R * 0.028), 2.0));
		float under = exp(-pow((depth - max(6.0, u_R * 0.07)) / max(1.5, u_R * 0.02), 2.0));
		lcol = mix(lcol, vec3(1.0), shine * 0.78);
		lcol *= mix(1.0, 0.62, under);
		float nd = clamp((-sd_i) / max(18.0, u_R * 0.26), 0.0, 1.0);
		lcol *= mix(0.40, 1.0, pow(nd, 0.8));
		float lit = exp(-pow((px.x - (u_cx + light_dir.x * rin * 0.45)) / max(8.0, rin * 0.34), 2.0));
		lcol = mix(lcol, min(lcol * 1.18 + vec3(0.05), vec3(1.0)), lit * 0.55);
		float grain = fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453);
		lcol *= 0.975 + grain * 0.05;
		vec2 cau = px - vec2(u_cx + light_dir.x * rin * 0.15, u_bottom + rin * 0.42);
		float caustic = exp(-length(cau / vec2(rin * 0.16, rin * 0.22)));
		lcol = mix(lcol, vec3(1.0), caustic * 0.28);
		rgb = lcol;
		alpha = liquid_alpha * inside_inner;
	} else if (inside_inner > 0.01) {
		vec3 empty_tint = mix(vec3(0.62, 0.76, 0.90), vec3(0.55, 0.62, 0.72), backdrop);
		float edge = smoothstep(max(18.0, u_wall), 0.0, -sd_i);
		rgb = empty_tint;
		alpha = mix(0.06, 0.30 + backdrop * 0.08, edge) * inside_inner;
		float bowl = exp(-length((px - vec2(u_cx - rin * 0.12, u_bottom + rin * 0.08)) / vec2(rin * 0.48, rin * 0.26)));
		rgb = mix(rgb, vec3(1.0), bowl * 0.22);
		alpha = max(alpha, bowl * 0.10 * inside_inner);
	}

	float wall = inside_outer * (1.0 - inside_inner);
	if (wall > 0.01) {
		vec3 glass = mix(vec3(0.86, 0.93, 1.0), vec3(0.62, 0.70, 0.80), backdrop);
		if (li >= 0) {
			glass = mix(glass, lcol, 0.42);
		}
		float fres = smoothstep(u_wall, 0.0, abs(sd_i));
		glass = mix(glass, vec3(1.0), fres * 0.35);
		float ga = mix(0.30, 0.48, backdrop);
		rgb = mix(rgb, glass, wall);
		alpha = max(alpha, wall * ga);
		alpha = max(alpha, wall * fres * 0.55);
	}

	// Elliptical mouth: the rim that sells the round opening.
	float ey = max(6.0, u_R * 0.155);
	vec2 lp = px - vec2(u_cx, u_top);
	vec2 oe = lp / vec2(u_R * 1.05, ey);
	vec2 ie = lp / vec2(rin * 0.98, ey * 0.55);
	float e_outer = length(oe);
	float e_inner = length(ie);
	float lip = smoothstep(1.06, 0.985, e_outer) * smoothstep(0.90, 1.02, e_inner);
	if (lip > 0.02) {
		float lip_light = clamp(0.28 + 0.85 * (-oe.x) + 0.55 * (-oe.y), 0.0, 1.0);
		vec3 lip_dark = mix(vec3(0.55, 0.66, 0.78), vec3(0.35, 0.42, 0.52), backdrop);
		vec3 lip_col = mix(lip_dark, vec3(1.0), lip_light);
		if (complete > 0.5) {
			lip_col = mix(lip_col, vec3(1.0, 0.82, 0.38), 0.72);
		}
		rgb = mix(rgb, lip_col, lip);
		alpha = max(alpha, lip * mix(0.88, 0.96, backdrop));
	}

	float cover = max(max(inside_outer, lip), inside_inner * 0.25);
	float streak_x = u_cx + light_dir.x * u_R * 0.62;
	float streak_w = max(9.0, u_R * 0.16);
	float streak = exp(-pow((px.x - streak_x) / streak_w, 2.0));
	streak *= smoothstep(u_top - 2.0, u_top + u_R * 0.35, px.y);
	streak *= smoothstep(u_bottom + u_R + 2.0, u_bottom + u_R * 0.15, px.y);
	float sharp = exp(-pow((px.x - streak_x) / max(2.8, u_R * 0.05), 2.0));
	float spec = clamp(streak * 0.62 + sharp * 0.55, 0.0, 1.0) * cover;
	rgb = mix(rgb, vec3(1.0), spec);
	alpha = max(alpha, spec * 0.85);

	float rim_x = u_cx - light_dir.x * u_R * 0.88;
	float rim = exp(-pow((px.x - rim_x) / max(2.0, u_R * 0.035), 2.0));
	rim *= inside_outer * smoothstep(u_top + 4.0, u_top + 30.0, px.y);
	vec3 rim_col = mix(vec3(0.80, 0.90, 1.0), vec3(0.95, 0.97, 1.0), backdrop);
	rgb = mix(rgb, rim_col, rim * 0.7);
	alpha = max(alpha, rim * 0.4);

	if (bubble_on > 0.5 && li >= 0 && inside_inner > 0.5) {
		float bd = length(px - bubble_px);
		float ring = smoothstep(1.8, 0.2, abs(bd - bubble_r));
		float specb = exp(-length(px - (bubble_px + vec2(-bubble_r * 0.32, -bubble_r * 0.34))) * (1.4 / max(bubble_r, 1.0)));
		rgb = mix(rgb, vec3(1.0), clamp(ring * 0.5 + specb * 0.85, 0.0, 1.0));
	}

	if (complete > 0.5) {
		float gold = smoothstep(max(7.0, u_wall * 0.55), 0.4, abs(sd_o));
		rgb = mix(rgb, vec3(1.0, 0.84, 0.42), gold * 0.55 * inside_outer);
	}

	if (rain_drops > 0.01 && cover > 0.2) {
		float lane = floor(px.x / 26.0);
		float lane_hash = fract(sin(lane * 17.13) * 43758.5);
		float show_lane = step(0.62, lane_hash);
		float slide = fract(rain_time * 0.12 + lane_hash);
		float along = fract(px.y / max(u_size.y, 1.0) - slide);
		vec2 drop_p = vec2(fract(px.x / 26.0) - 0.5, along - 0.18);
		float drop = smoothstep(0.16, 0.02, length(drop_p * vec2(2.4, 7.0)));
		float bead = drop * show_lane * rain_drops;
		rgb = mix(rgb, vec3(0.82, 0.90, 1.0), bead * 0.65);
		alpha = max(alpha, bead * 0.55);
	}

	float outer_aa = max(inside_outer, lip);
	alpha *= outer_aa;
	if (alpha < 0.004) {
		discard;
	}
	COLOR = vec4(clamp(rgb, 0.0, 1.0), clamp(alpha, 0.0, 1.0));
}
