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

// Detalhe "pintado à mão" de cada voxel: chanfro claro nas quinas vivas
// (COLOR.a guarda quais lados da face são quina, UV2 = posição na face) e uma
// textura miúda 4x4 dentro da face. Os dois somem quando o voxel fica menor
// que poucos pixels na tela (sem cintilar de longe).
float hash_voxel(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 detalhe_voxel(vec3 base, vec2 uv, float alfa, float topo) {
	int m = int(round(alfa * 15.0));
	float d = 1.0;
	if ((m & 1) != 0) { d = min(d, uv.x); }
	if ((m & 2) != 0) { d = min(d, 1.0 - uv.x); }
	if ((m & 4) != 0) { d = min(d, uv.y); }
	if ((m & 8) != 0) { d = min(d, 1.0 - uv.y); }
	float px = fwidth(uv.x) + fwidth(uv.y);
	float largura = max(0.08, px * 0.9);
	float chanfro = 1.0 - smoothstep(0.0, largura, d);
	// fio escuro bem na quina: separa um bloco do outro mesmo com a mesma cor
	float fio = 1.0 - smoothstep(0.0, max(0.035, px * 0.6), d);
	float perto = clamp(1.0 - px * 2.2, 0.0, 1.0);
	base *= 1.0 + chanfro * (0.07 + 0.13 * topo) * (0.4 + 0.6 * perto);
	base *= 1.0 - fio * 0.2 * (0.45 + 0.55 * perto);
	vec2 cel = floor(uv * 4.0);
	float h = hash_voxel(cel + base.rg * 97.3 + base.b * 31.7);
	base *= 1.0 + (h - 0.5) * 0.13 * perto;
	return base;
}

void fragment() {
	if (pos_mundo.y > corte_y) {
		discard;
	}
	vec3 base = mix(COLOR.rgb, tinta.rgb * (0.4 + 1.6 * dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), tinta.a);
	base = detalhe_voxel(base, UV2, COLOR.a, max(normal_mundo.y, 0.0));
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
