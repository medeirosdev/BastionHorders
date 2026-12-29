class_name Projetil
extends Node3D
## Flechas, pedras, orbes e afins. Os que voam em arco miram o chão onde o
## alvo estava (dá para desviar); os retos perseguem o alvo.

const ARCO := ["pedra", "bala", "bomba", "acido", "pedrinha", "missil"]
const MAGICOS := {
	"orbe": Color("#ffe9a0"), "gelo": Color("#8fe3ff"), "fogo": Color("#ff8a2a"),
	"meteoro": Color("#c08cff"), "acido": Color("#9aff6a"),
}
const VELOCIDADE := {"flecha": 18.0, "virote": 22.0, "pedrinha": 14.0, "pedra": 9.0, "bala": 11.0,
	"bomba": 9.0, "acido": 9.0, "orbe": 11.0, "gelo": 12.0, "fogo": 11.0, "meteoro": 12.0,
	"tiro": 48.0, "obus": 26.0, "missil": 11.0}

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
	match t:
		"tiro":
			p.tocar_som(String(info.get("som", "tiro_fuzil")), origem, -9.0)
			Efeitos.clarao_tiro(p, origem, destino)
		"obus":
			p.tocar_som("canhao_tanque", origem, -3.0)
			Efeitos.clarao_tiro(p, origem, destino, 2.2)
		"missil":
			p.tocar_som("missil", origem, -5.0)
		"flecha", "virote", "pedrinha":
			p.tocar_som("arco_soltar", origem, -12.0)
		"pedra", "bala", "bomba", "acido":
			p.tocar_som("arremesso", origem, -6.0)
		"gelo":
			p.tocar_som("projetil_gelo", origem, -10.0)
		_:
			p.tocar_som("projetil_fogo", origem, -12.0)


func _montar() -> void:
	if MAGICOS.has(tipo) and tipo != "acido":
		var cor: Color = MAGICOS[tipo]
		var esfera := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = cor
		mat.emission_enabled = true
		mat.emission = cor
		mat.emission_energy_multiplier = 4.0
		sm.material = mat
		esfera.mesh = sm
		add_child(esfera)
		add_child(Efeitos.rastro(cor))
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosRTS.malha(tipo)
		add_child(mi)
		if tipo == "bomba" or tipo == "acido":
			add_child(Efeitos.rastro(Color("#ffb02e") if tipo == "bomba" else Color("#9aff6a")))
		elif tipo == "missil":
			add_child(Efeitos.rastro(Color("#c8c4bc")))
			add_child(Efeitos.rastro(Color("#ffb02e")))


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
	if dir.length() > 0.001:
		look_at(p + dir, Vector3.UP)
		rotate_object_local(Vector3.UP, PI)
	if k >= 1.0:
		_impacto()


func _impacto() -> void:
	var a := atacante if is_instance_valid(atacante) else null
	if tipo in ARCO or area > 0.0:
		partida.causar_dano_area(a, time, dano, tipo_dano, area if area > 0.0 else 0.6, global_position, extra)
		var cor := Color("#d8c8a0")
		match tipo:
			"bala", "bomba", "obus", "missil": cor = Color("#ffb02e")
			"acido": cor = Color("#9aff6a")
			"gelo": cor = Color("#8fe3ff")
			"fogo": cor = Color("#ff7a1a")
			"orbe": cor = Color("#ffe9a0")
			"meteoro": cor = Color("#c08cff")
		Efeitos.explosao(partida, global_position, maxf(0.6, area), cor)
		partida.tocar_som("impacto_pesado" if tipo in ["pedra", "bala", "bomba", "obus", "missil"] else "projetil_impacto", global_position, -8.0)
	elif alvo != null and is_instance_valid(alvo) and alvo.vivo:
		partida.causar_dano(a, alvo, dano, tipo_dano, 0.0, alvo.global_position, extra)
		if tipo in ["flecha", "virote", "pedrinha"]:
			partida.tocar_som("flecha_crava", global_position, -14.0)
		elif MAGICOS.has(tipo):
			Efeitos.explosao(partida, global_position, 0.4, MAGICOS[tipo])
	partida.projeteis.erase(self)
	queue_free()
