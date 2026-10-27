shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float radius = length(p);
	float wobble = sin((p.x + p.y) * 7.0 + TIME * 2.4) * 0.06;
	float alpha = (1.0 - smoothstep(0.38 + wobble, 1.0, radius)) * COLOR.a;
	ALBEDO = mix(vec3(0.055, 0.048, 0.043), COLOR.rgb, 0.28);
	ALPHA = alpha * 0.62;
}
