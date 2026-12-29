shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

// Barra de vida sempre de frente para a câmera.
instance uniform float fracao = 1.0;
instance uniform vec4 cor_time : source_color = vec4(1.0);

void vertex() {
	// billboard mantendo a escala do nó
	vec3 escala = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(escala.x, 0, 0, 0), vec4(0, escala.y, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 uv = UV;
	float borda = step(uv.x, 0.03) + step(0.97, uv.x) + step(uv.y, 0.12) + step(0.88, uv.y);
	vec3 vida = mix(vec3(0.9, 0.2, 0.15), vec3(0.35, 0.9, 0.35), smoothstep(0.25, 0.6, fracao));
	vec3 cor = uv.x < fracao ? vida : vec3(0.08);
	cor = mix(cor, cor_time.rgb * 0.8, clamp(borda, 0.0, 1.0));
	ALBEDO = cor;
}
