shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Contorno de silhueta em tela cheia: uma linha escura e fina onde um objeto
// fica na frente de outro (salto de profundidade). Separa unidades, prédios e o chão sem mexer nas cores.
// Fica num quad 2x2 preso à câmera; o vertex joga ele direto na tela.

uniform sampler2D prof : hint_depth_texture, filter_nearest;
uniform float forca = 0.78;
uniform float espessura = 1.0;
uniform vec3 cor_linha : source_color = vec3(0.035, 0.04, 0.06);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear(vec2 uv, mat4 inv_proj) {
	float d = texture(prof, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = espessura / VIEWPORT_SIZE;
	float c = linear(SCREEN_UV, INV_PROJECTION_MATRIX);
	if (c > 380.0) {
		discard;  // céu / fundo
	}
	float l = linear(SCREEN_UV + vec2(-px.x, 0.0), INV_PROJECTION_MATRIX);
	float r = linear(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float u = linear(SCREEN_UV + vec2(0.0, -px.y), INV_PROJECTION_MATRIX);
	float b = linear(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	// só o lado de trás do salto escurece: a linha fica colada no objeto da frente.
	// Limiar em metros, crescendo um pouco com a distância (o chão inclinado
	// sozinho nunca passa dele).
	float salto = max(max(l - c, r - c), max(u - c, b - c));
	float limiar = 0.16 * max(1.0, c / 30.0);
	float a = smoothstep(limiar, limiar * 2.2, salto) * forca;
	// de muito longe as linhas somem aos poucos (senão vira chuvisco)
	a *= 1.0 - smoothstep(80.0, 150.0, c);
	if (a < 0.01) {
		discard;
	}
	ALBEDO = cor_linha;
	ALPHA = a;
}
