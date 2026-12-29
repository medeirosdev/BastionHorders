shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Material único de todos os modelos voxel.
// COLOR = cor do voxel já com AO; UV.x = brilho (emissão); UV.y = rugosidade.

uniform float energia_brilho = 3.0;
// Brilho global (scripts/ui/visual.gd): multiplica toda a emissão dos voxels.
global uniform float brilho_emissao;
// Clarão branco ao levar dano (por instância, controlado pelo RigVoxel).
instance uniform float flash = 0.0;
// Aura elemental (rgb = cor, a = força): bolsa encantada, inimigo em chamas/congelado.
instance uniform vec4 aura = vec4(0.0);
// Tinta do material (rgb = cor, a = quanto tinge): bolsas de couro, seda etc.
instance uniform vec4 tinta = vec4(0.0);

global uniform float molhado;
// Estações (Ambiente): neve acumulada nas faces de cima e o tom do outono.
global uniform float neve_chao;
global uniform float tinta_outono;
// 1 no terreno e nas árvores (o outono só tinge o cenário).
instance uniform float terreno = 0.0;
// Construção: tudo acima desta altura (mundo) some. 1000 = inteiro.
instance uniform float corte_y = 1000.0;
// Fantasma de posicionamento (rgb = cor, a > 0 liga).
instance uniform vec4 fantasma = vec4(0.0);

varying vec3 pos_mundo;
varying vec3 normal_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float poca_ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)),
		dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	if (pos_mundo.y > corte_y) {
		discard;
	}
	vec3 base = mix(COLOR.rgb, tinta.rgb * (0.4 + 1.6 * dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), tinta.a);
	float rug = UV.y;
	// chuva: poças escuras e lisas no chão (só calcula quando está molhado)
	if (molhado > 0.0) {
		float poca = molhado * smoothstep(0.6, 0.9, normal_mundo.y) * smoothstep(0.35, 0.6, poca_ruido(pos_mundo.xz * 1.3) + 0.25);
		base *= 1.0 - poca * 0.35;
		rug = mix(rug, 0.06, poca);
	}
	// outono: o verde do cenário puxa para o amarelo e o ferrugem
	if (tinta_outono > 0.0 && terreno > 0.0) {
		float verde = clamp((base.g - max(base.r, base.b)) * 5.0, 0.0, 1.0);
		vec3 ferrugem = vec3(base.g * 1.05, base.g * 0.72, base.b * 0.55);
		base = mix(base, ferrugem, verde * tinta_outono);
	}
	// neve: cobre o que está virado para cima, em manchas que crescem
	if (neve_chao > 0.0) {
		float topo = smoothstep(0.55, 0.9, normal_mundo.y);
		float mancha = poca_ruido(pos_mundo.xz * 0.9) * 0.6 + poca_ruido(pos_mundo.xz * 3.1) * 0.4;
		float k = topo * smoothstep(1.0 - neve_chao, 1.25 - neve_chao, mancha + 0.15);
		base = mix(base, vec3(0.9, 0.93, 0.97), k);
		rug = mix(rug, 0.85, k);
	}
	ALBEDO = mix(mix(base, aura.rgb, aura.a * 0.35), vec3(1.0), flash * 0.8);
	ROUGHNESS = rug;
	SPECULAR = 0.45;
	EMISSION = COLOR.rgb * UV.x * energia_brilho * brilho_emissao + vec3(1.0, 0.92, 0.85) * flash * 1.2
		+ aura.rgb * aura.a * (0.6 + 1.4 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0));
}
