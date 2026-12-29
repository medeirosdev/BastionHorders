class_name Reliquia
extends Node3D
## Artefato neutro no mapa. Soldados de um time só, parados perto dela por
## alguns segundos, capturam; o bônus vale para todo o time enquanto ela for
## dele. Inimigos por perto travam a captura.

const RAIO := 2.8
const TEMPO_CAPTURA := 6.0
const TIPOS := {
	"ouro": {"nome": "Relíquia do Ouro", "desc": "+20% de todo o ouro recebido", "cor": Color("#ffd23f")},
	"visao": {"nome": "Olho Antigo", "desc": "+30% de visão das unidades e visão em volta da relíquia", "cor": Color("#8fe3ff")},
	"velocidade": {"nome": "Pena do Vento", "desc": "+12% de velocidade das unidades", "cor": Color("#9aff8a")},
}

var partida: Partida
var tipo := "ouro"
var dono := -1  # time
var progresso := 0.0
var time_capturando := -1
var _gema: MeshInstance3D
var _anel: MeshInstance3D
var _barra: MeshInstance3D
var _rotulo: Label3D


func configurar(p: Partida, t: String, c: Vector2i) -> void:
	partida = p
	tipo = t
	position = Mapa.centro_celula(c)
	var base := MeshInstance3D.new()
	base.mesh = ModelosRTS.malha("pedestal")
	add_child(base)
	_gema = MeshInstance3D.new()
	_gema.mesh = ModelosRTS.malha("gema_" + t)
	_gema.position = Vector3(0, 1.35, 0)
	add_child(_gema)
	_anel = Efeitos.criar_anel(RAIO * 2.0, Color(1, 1, 1), 0.35, 1)
	add_child(_anel)
	_barra = Efeitos.criar_anel(1.2, TIPOS[t]["cor"], 0.9, 1)
	_barra.position.y = 0.05
	_barra.visible = false
	add_child(_barra)
	_rotulo = Label3D.new()
	_rotulo.text = TIPOS[t]["nome"]
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.no_depth_test = true
	_rotulo.font_size = 40
	_rotulo.pixel_size = 0.008
	_rotulo.outline_size = 10
	_rotulo.modulate = TIPOS[t]["cor"].lightened(0.3)
	_rotulo.position = Vector3(0, 2.4, 0)
	add_child(_rotulo)


func _process(delta: float) -> void:
	if _gema:
		_gema.rotation.y += delta * 1.4
		_gema.position.y = 1.35 + sin(Time.get_ticks_msec() * 0.002) * 0.1


## Chamado pela partida a cada meio segundo.
func atualizar(passo: float) -> void:
	var presentes := {}
	for e: Entidade in partida._entidades_em(global_position, RAIO):
		if e is Unidade and e.vivo and not (e as Unidade).eh_coletor() and (e as Unidade).guarnicao == null \
				and e.time >= 0 and e.time <= 1 and e.global_position.distance_to(global_position) <= RAIO:
			presentes[e.time] = true
	if presentes.size() != 1:
		if presentes.is_empty() and progresso > 0.0:
			progresso = maxf(0.0, progresso - passo * 0.5)
		_mostrar_barra()
		return
	var t: int = presentes.keys()[0]
	if t == dono:
		progresso = 0.0
		_mostrar_barra()
		return
	if t != time_capturando:
		time_capturando = t
		progresso = 0.0
	progresso += passo
	if progresso >= TEMPO_CAPTURA:
		_capturar(t)
	_mostrar_barra()


func _capturar(t: int) -> void:
	var antigo := dono
	dono = t
	progresso = 0.0
	time_capturando = -1
	var cor := Color.WHITE
	for j in partida.jogadores:
		if j.time == t:
			cor = j.cor
			break
	_anel.set_instance_shader_parameter("cor", Color(cor.r, cor.g, cor.b, 0.8))
	partida.recalcular_reliquias()
	for j in partida.jogadores:
		if j.time == t:
			j.avisar("%s capturada: %s" % [TIPOS[tipo]["nome"], TIPOS[tipo]["desc"]], TIPOS[tipo]["cor"])
		elif j.time == antigo:
			j.avisar("Perdemos a %s!" % TIPOS[tipo]["nome"], Color("#ff7a5a"))
	partida.tocar_som("ui_ok", global_position, 0.0)


func _mostrar_barra() -> void:
	_barra.visible = progresso > 0.0
	if _barra.visible:
		var k := clampf(progresso / TEMPO_CAPTURA, 0.05, 1.0)
		_barra.scale = Vector3(k * RAIO * 1.6, 1, k * RAIO * 1.6)
