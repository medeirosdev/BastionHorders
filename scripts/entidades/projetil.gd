class_name Projetil
extends Node3D
## Flechas, pedras, orbes e afins. Os que voam em arco miram o chão onde o
## alvo estava (dá para desviar); os retos perseguem o alvo.
## O visual (modelo, rastro, clarão, impacto) sai de VISUAIS e não mexe na
## simulação: as torres de cada facção trocam só a aparência do tiro.

const ARCO := ["pedra", "bala", "bomba", "acido", "pedrinha", "missil"]
const MAGICOS := {
	"orbe": Color("#ffe9a0"), "gelo": Color("#8fe3ff"), "fogo": Color("#ff8a2a"),
	"meteoro": Color("#c08cff"), "acido": Color("#9aff6a"),
}
const VELOCIDADE := {"flecha": 18.0, "virote": 22.0, "pedrinha": 14.0, "pedra": 9.0, "bala": 11.0,
	"bomba": 9.0, "acido": 9.0, "orbe": 11.0, "gelo": 12.0, "fogo": 11.0, "meteoro": 12.0,
	"tiro": 48.0, "obus": 26.0, "missil": 11.0}

## Visual de cada tiro. Campos (todos opcionais):
##   malha: modelo em ModelosRTS · nucleo: bolinha acesa · brilho: [cor, tamanho]
##   fita: rastro aceso [cor, largura, vida] · fumaca: rastro de fumaça [cor, largura, vida]
##   faisca: fagulhas soltas no voo · impacto: estilo do FX · cor: do impacto
##   boca: [estilo, força] do clarão de saída · som · giro: "rola" ou "capota"
const VISUAIS := {
	# padrão (unidades e torres dos Humanos)
	"flecha": {"malha": "flecha", "fita": [Color(1, 1, 1, 0.55), 0.045, 0.18], "impacto": "madeira", "boca": ["corda", 1.0]},
	"virote": {"malha": "virote", "fita": [Color(1, 1, 1, 0.55), 0.05, 0.22], "impacto": "faisca", "boca": ["corda", 1.0]},
	"pedrinha": {"malha": "pedrinha", "fita": [Color(0.9, 0.85, 0.7, 0.3), 0.03, 0.12], "impacto": "madeira"},
	"pedra": {"malha": "pedra", "fumaca": [Color(0.55, 0.5, 0.42, 0.35), 0.1, 0.4], "impacto": "terra", "giro": "capota"},
	"bala": {"malha": "bala", "fumaca": [Color(0.45, 0.43, 0.4, 0.5), 0.09, 0.5], "impacto": "explosao", "cor": Color("#ff9a3a"), "boca": ["polvora", 1.2], "som": "canhao_tanque"},
	"bomba": {"malha": "bomba", "faisca": Color("#ffb040"), "fumaca": [Color(0.4, 0.38, 0.35, 0.4), 0.07, 0.45], "impacto": "explosao", "cor": Color("#ff9a3a"), "giro": "capota"},
	"acido": {"malha": "acido", "brilho": [Color("#9aff6a"), 0.6], "fita": [Color("#9aff6a"), 0.1, 0.3], "impacto": "acido", "cor": Color("#9aff6a")},
	"orbe": {"nucleo": Color("#ffe9a0"), "brilho": [Color("#ffe9a0"), 0.7], "fita": [Color("#ffd870"), 0.1, 0.3], "impacto": "magia", "cor": Color("#ffe9a0")},
	"gelo": {"malha": "cristal_gelo", "brilho": [Color("#8fe3ff"), 0.7], "fita": [Color("#8fe3ff"), 0.1, 0.35], "impacto": "gelo", "cor": Color("#8fe3ff"), "giro": "rola"},
	"fogo": {"nucleo": Color("#ff8a2a"), "brilho": [Color("#ff8a2a"), 0.9], "fita": [Color("#ff7a1a"), 0.14, 0.3], "faisca": Color("#ff9a3a"), "impacto": "fogo", "cor": Color("#ff7a1a")},
	"meteoro": {"nucleo": Color("#c08cff"), "brilho": [Color("#c08cff"), 0.9], "fita": [Color("#a070ff"), 0.14, 0.4], "faisca": Color("#d0a0ff"), "impacto": "magia", "cor": Color("#c08cff")},
	"tiro": {"brilho": [Color("#ffd870"), 0.2], "fita": [Color("#fff0b0"), 0.04, 0.07], "impacto": "faisca", "boca": ["polvora", 0.5], "som": "tiro_fuzil"},
	"obus": {"malha": "obus", "brilho": [Color("#ffb060"), 0.25], "fita": [Color("#ffb060"), 0.04, 0.08], "fumaca": [Color(0.6, 0.58, 0.55, 0.35), 0.08, 0.4], "impacto": "explosao", "cor": Color("#ff9a3a"), "boca": ["polvora", 1.6], "som": "canhao_tanque"},
	"missil": {"malha": "missil", "brilho": [Color("#ffb02e"), 0.45], "fita": [Color("#ffb040"), 0.06, 0.12], "fumaca": [Color(0.82, 0.8, 0.77, 0.55), 0.14, 1.0], "impacto": "explosao", "cor": Color("#ff9a3a"), "som": "missil"},
	# goblins
	"flecha_goblin": {"malha": "flecha_goblin", "fita": [Color(0.8, 1, 0.6, 0.45), 0.045, 0.16], "impacto": "madeira", "giro": "rola", "boca": ["corda", 1.0]},
	"arpao_corda": {"malha": "arpao", "fumaca": [Color(0.5, 0.36, 0.22, 0.95), 0.018, 0.6], "impacto": "faisca", "boca": ["corda", 1.0]},
	"barril": {"malha": "barril_polvora", "faisca": Color("#ffb040"), "fumaca": [Color(0.35, 0.33, 0.3, 0.5), 0.08, 0.5], "impacto": "explosao", "cor": Color("#ffa02a"), "giro": "capota", "som": "arremesso"},
	"bola_neve": {"malha": "bola_neve", "fita": [Color(0.9, 0.97, 1, 0.5), 0.08, 0.25], "impacto": "gelo", "giro": "capota"},
	# mágicos
	"seta_arcana": {"nucleo": Color("#c9f4ff"), "brilho": [Color("#8fe3ff"), 0.5], "fita": [Color("#8fe3ff"), 0.07, 0.3], "impacto": "magia", "cor": Color("#8fe3ff"), "boca": ["arcano", 0.6], "som": "projetil_gelo"},
	"lanca_luz": {"malha": "lanca_luz", "brilho": [Color("#ffe08a"), 0.7], "fita": [Color("#ffe08a"), 0.1, 0.35], "impacto": "magia", "cor": Color("#ffe08a"), "boca": ["arcano", 1.0], "som": "projetil_fogo"},
	"orbe_arcano": {"nucleo": Color("#e0c8ff"), "brilho": [Color("#a070ff"), 1.2], "fita": [Color("#a070ff"), 0.2, 0.4], "faisca": Color("#d0b0ff"), "impacto": "magia", "cor": Color("#b080ff"), "boca": ["arcano", 1.4], "som": "projetil_fogo"},
	"estilhaco_gelo": {"malha": "cristal_gelo", "brilho": [Color("#8fe3ff"), 0.7], "fita": [Color("#bfefff"), 0.1, 0.35], "faisca": Color("#dff8ff"), "impacto": "gelo", "giro": "rola", "boca": ["arcano", 0.8]},
	"estrela_cadente": {"nucleo": Color("#fff0b0"), "brilho": [Color("#ffd870"), 1.1], "fita": [Color("#ffd870"), 0.18, 0.6], "faisca": Color("#fff0b0"), "impacto": "magia", "cor": Color("#ffd870"), "som": "projetil_fogo"},
	# corrompidos
	"espinho_osso": {"malha": "espinho_osso", "fita": [Color("#c070ff"), 0.04, 0.2], "impacto": "osso", "cor": Color("#c070ff")},
	"lanca_osso": {"malha": "lanca_osso", "fita": [Color("#c070ff"), 0.07, 0.3], "impacto": "osso", "cor": Color("#c070ff")},
	"cranio_fogo": {"malha": "cranio", "brilho": [Color("#c070ff"), 0.9], "fita": [Color("#a050e0"), 0.2, 0.45], "fumaca": [Color(0.2, 0.1, 0.25, 0.5), 0.12, 0.6], "faisca": Color("#d890ff"), "impacto": "osso", "cor": Color("#c070ff"), "boca": ["arcano", 1.0], "som": "el_abismo"},
	"gelo_negro": {"malha": "cristal_negro", "brilho": [Color("#a060e0"), 0.6], "fita": [Color("#8040c0"), 0.1, 0.35], "impacto": "magia", "cor": Color("#a060e0"), "giro": "rola"},
	# afogados
	"arpao": {"malha": "arpao_coral", "fita": [Color(0.7, 0.95, 1, 0.45), 0.04, 0.25], "impacto": "agua", "cor": Color("#5adfd8"), "boca": ["corda", 1.0]},
	"arpao_grande": {"malha": "arpao_grande", "fita": [Color(0.7, 0.95, 1, 0.55), 0.07, 0.3], "impacto": "agua", "cor": Color("#5adfd8")},
	"bala_coral": {"malha": "bala_coral", "fumaca": [Color(0.85, 0.95, 1, 0.45), 0.1, 0.45], "impacto": "agua", "cor": Color("#5adfd8"), "boca": ["polvora", 1.0], "giro": "capota", "som": "canhao_tanque"},
	"bolha_agua": {"nucleo": Color("#a0fff0"), "brilho": [Color("#5affc8"), 0.8], "fita": [Color("#5adfd8"), 0.14, 0.35], "impacto": "agua", "cor": Color("#5affc8")},
	# forjados
	"rebite": {"malha": "rebite", "brilho": [Color("#ff9a40"), 0.25], "fita": [Color("#ff9a40"), 0.035, 0.12], "impacto": "faisca", "boca": ["vapor", 0.5]},
	"virote_aco": {"malha": "virote_aco", "fumaca": [Color(0.92, 0.92, 0.9, 0.4), 0.06, 0.35], "impacto": "faisca", "boca": ["vapor", 0.8]},
	"bala_vapor": {"malha": "bala_vapor", "brilho": [Color("#ff9a4a"), 0.3], "fumaca": [Color(0.92, 0.92, 0.9, 0.5), 0.1, 0.6], "impacto": "explosao", "cor": Color("#ff8a2a"), "boca": ["vapor", 1.4], "som": "canhao_tanque"},
	"capsula_cryo": {"malha": "capsula_cryo", "brilho": [Color("#8fe3ff"), 0.45], "fumaca": [Color(0.85, 0.95, 1, 0.45), 0.08, 0.45], "impacto": "gelo", "boca": ["vapor", 0.8], "giro": "rola"},
	# feras
	"espinho": {"malha": "espinho", "fita": [Color(0.7, 1, 0.5, 0.45), 0.045, 0.16], "impacto": "madeira"},
	"presa": {"malha": "presa", "fita": [Color(1, 1, 0.95, 0.5), 0.05, 0.22], "impacto": "faisca", "giro": "rola"},
	"pedra_musgo": {"malha": "pedra_musgo", "fumaca": [Color(0.5, 0.45, 0.36, 0.35), 0.1, 0.4], "impacto": "terra", "giro": "capota"},
	# spec ops
	"tiro_pesado": {"brilho": [Color("#ff7a4a"), 0.22], "fita": [Color("#ff6a4a"), 0.045, 0.1], "impacto": "faisca", "boca": ["polvora", 1.0], "som": "tiro_mira"},
}

static var _nucleos: Dictionary = {}

var partida: Partida
var atacante: Entidade
var time := 0
var alvo: Entidade
var tipo := "flecha"
var dano := 0.0
var tipo_dano := "perfurante"
var area := 0.0
var extra: Dictionary = {}
var _de := Vector3.ZERO
var _para := Vector3.ZERO
var _t := 0.0
var _duracao := 1.0
var _altura_arco := 0.0
var visual := ""
var _vis: Node3D
var _giro := ""


static func disparar(p: Partida, a: Entidade, al: Entidade, t: String, d: float, td: String, ar: float, info: Dictionary) -> void:
	var origem := a.global_position + Vector3(0, a.altura_alvo + 0.25, 0)
	disparar_de(p, a, origem, al, t, d, td, ar, info, 0.0)


static func disparar_de(p: Partida, a: Entidade, origem: Vector3, al: Entidade, t: String, d: float,
		td: String, ar: float, info: Dictionary, espalha: float) -> void:
	if t == "raio_runico" or t == "feixe_dreno":
		# instantâneos
		var cor := Color("#8fe3ff") if t == "raio_runico" else Color("#c070ff")
		Efeitos.raio(p, origem, al.centro(), cor, 0.2 if t == "raio_runico" else 0.12)
		p.causar_dano(a, al, d, td, ar, al.global_position, info)
		if ar > 0.0:
			Efeitos.explosao(p, al.global_position + Vector3(0, 0.3, 0), ar, cor)
		p.tocar_som("projetil_impacto" if t == "raio_runico" else "el_abismo", al.global_position, -10.0)
		return
	var pr := Projetil.new()
	pr.partida = p
	pr.atacante = a
	pr.time = a.time
	pr.alvo = al
	pr.tipo = t
	pr.dano = d
	pr.tipo_dano = td
	pr.area = ar
	pr.extra = info
	pr.visual = _visual_de(a, t)
	pr._de = origem
	var destino := al.centro()
	if t in ARCO:
		destino = Vector3(al.global_position.x, 0.1, al.global_position.z)
		if espalha > 0.0:
			destino += Vector3(p.rng.randf_range(-espalha, espalha), 0, p.rng.randf_range(-espalha, espalha))
	pr._para = destino
	var dist := origem.distance_to(destino)
	pr._duracao = maxf(0.12, dist / VELOCIDADE.get(t, 12.0))
	pr._altura_arco = dist * (0.35 if t in ARCO else (0.0 if t in ["tiro", "obus"] else 0.08))
	if t == "missil":
		pr._altura_arco = dist * 0.22 + 1.2
	p.mundo.add_child(pr)
	p.projeteis.append(pr)
	pr.global_position = origem
	pr._montar()
	var est: Dictionary = VISUAIS.get(pr.visual, {})
	var som := String(info.get("som", est.get("som", "")))
	if som == "":
		match t:
			"flecha", "virote", "pedrinha": som = "arco_soltar"
			"pedra", "bala", "bomba", "acido": som = "arremesso"
			"gelo": som = "projetil_gelo"
			_: som = "projetil_fogo"
	p.tocar_som(som, origem, -7.0 if som in ["canhao_tanque", "missil"] else -11.0)
	if est.has("boca"):
		var bc: Array = est["boca"]
		FX.boca(p, origem, destino - origem, String(bc[0]), est.get("cor", Color("#ffd27a")), float(bc[1]))


## Torres trocam o visual pelo da facção; unidades usam o tiro padrão.
static func _visual_de(a: Entidade, t: String) -> String:
	if a is Estrutura and a.jogador != null and String((a as Estrutura).info.get("categoria", "")) == "torre":
		var v := TorresVoxel.visual_tiro(a.jogador.faccao, t)
		if VISUAIS.has(v):
			return v
	return t


func _montar() -> void:
	var est: Dictionary = VISUAIS.get(visual, VISUAIS.get(tipo, {}))
	if est.has("malha"):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosRTS.malha(String(est["malha"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_vis = mi
	if est.has("nucleo"):
		var cor: Color = est["nucleo"]
		var n := MeshInstance3D.new()
		n.mesh = _nucleo(cor)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	if est.has("brilho"):
		var br: Array = est["brilho"]
		var g := MeshInstance3D.new()
		g.mesh = FX._malha_quad()
		g.material_override = FX.material_cor(FX.tex_brilho(), br[0], 1)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.scale = Vector3.ONE * float(br[1])
		add_child(g)
	if est.has("fita"):
		var f: Array = est["fita"]
		FX.fita(partida, self, f[0], float(f[1]), float(f[2]), true)
	if est.has("fumaca"):
		var f: Array = est["fumaca"]
		var fm := FX.fita(partida, self, f[0], float(f[1]), float(f[2]), false)
		(fm as FX.Fita).abre = true
	if est.has("faisca") and not FX.baixa(partida):
		add_child(_fagulhas(est["faisca"]))
	_giro = String(est.get("giro", ""))


## Bolinha acesa (núcleo dos tiros mágicos), guardada por cor.
static func _nucleo(cor: Color) -> SphereMesh:
	var chave := cor.to_html()
	if _nucleos.has(chave):
		return _nucleos[chave]
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 10
	sm.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor.lightened(0.4)
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = 4.0
	sm.material = mat
	_nucleos[chave] = sm
	return sm


## Fagulhas que vão ficando para trás no voo.
static func _fagulhas(cor: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.4
	p.local_coords = false
	p.mesh = FX._malha_quad()
	p.material_override = FX.material(FX.tex_brilho(), true, 2)
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, -2.5, 0)
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.16
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.9), cor, Color(0, 0, 0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func passo(delta: float) -> void:
	if partida == null or partida.pausado:
		return
	_t += delta
	if alvo != null and is_instance_valid(alvo) and alvo.vivo and not (tipo in ARCO):
		_para = alvo.centro()
	var k := clampf(_t / _duracao, 0.0, 1.0)
	var p := _de.lerp(_para, k)
	p.y += sin(k * PI) * _altura_arco
	var antes := global_position
	global_position = p
	var dir := p - antes
	if dir.length() > 0.001 and absf(dir.normalized().y) < 0.999:
		look_at(p + dir, Vector3.UP)
		rotate_object_local(Vector3.UP, PI)
	if _vis != null:
		match _giro:
			"capota": _vis.rotate_x(delta * 12.0)
			"rola": _vis.rotate_z(delta * 16.0)
	if k >= 1.0:
		_impacto()


func _impacto() -> void:
	var a := atacante if is_instance_valid(atacante) else null
	var est: Dictionary = VISUAIS.get(visual, VISUAIS.get(tipo, {}))
	var estilo := String(est.get("impacto", "faisca"))
	var cor: Color = est.get("cor", Color("#ffb02e"))
	if tipo in ARCO or area > 0.0:
		partida.causar_dano_area(a, time, dano, tipo_dano, area if area > 0.0 else 0.6, global_position, extra)
		FX.impacto(partida, global_position, estilo, cor, maxf(0.6, area))
		partida.tocar_som("impacto_pesado" if estilo in ["explosao", "terra"] else "projetil_impacto", global_position, -8.0)
	elif alvo != null and is_instance_valid(alvo) and alvo.vivo:
		partida.causar_dano(a, alvo, dano, tipo_dano, 0.0, alvo.global_position, extra)
		FX.impacto(partida, global_position, estilo, cor, 0.4)
		if estilo in ["madeira", "faisca"] and tipo != "tiro":
			partida.tocar_som("flecha_crava", global_position, -14.0)
	partida.projeteis.erase(self)
	queue_free()
