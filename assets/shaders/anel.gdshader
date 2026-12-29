shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// Anel no chão: cor do time sob as unidades, seleção e marcas de ordem.
instance uniform vec4 cor : source_color = vec4(1.0);

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float anel = smoothstep(0.62, 0.72, r) * (1.0 - smoothstep(0.88, 0.98, r));
	float miolo = (1.0 - smoothstep(0.0, 0.7, r)) * 0.12;
	ALBEDO = cor.rgb;
	ALPHA = (anel + miolo) * cor.a;
}
