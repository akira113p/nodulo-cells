shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV - vec2(0.5, 0.74);
	float taper = mix(0.13, 0.52, clamp(UV.y, 0.0, 1.0));
	float body = 1.0 - smoothstep(taper * 0.56, taper, abs(p.x));
	float base = smoothstep(0.02, 0.22, UV.y);
	float tip = 1.0 - smoothstep(0.58, 0.98, UV.y + abs(p.x) * 0.30);
	float flicker = 0.82 + 0.18 * sin(TIME * 17.0 + UV.y * 21.0 + UV.x * 8.0);
	float alpha = body * base * tip * flicker * COLOR.a;
	vec3 hot = mix(vec3(1.0, 0.12, 0.015), vec3(1.0, 0.76, 0.16), clamp(UV.y * 1.35, 0.0, 1.0));
	ALBEDO = hot * COLOR.rgb;
	EMISSION = hot * COLOR.rgb * 0.72;
	ALPHA = alpha;
}
