class_name Civil
extends Node3D
## Morador de uma Casa. Não luta e o inimigo não mira nele: vive a rotina
## (café na mesinha da porta, leitura, passeio, conversa; as crianças brincam e
## crescem) e se esconde dentro de casa quando há inimigos por perto.
##
## É filho da casa: some com ela na névoa e morre quando ela cai.

const VEL_ADULTO := 1.3
const VEL_CRIANCA := 2.1
const IDADE_ADULTA := 150.0  # segundos até a criança virar adulto

var casa: Estrutura
var rig: RigVoxel
var crianca := false
var idade := 0.0
var estado := ""
var t_estado := 0.0
var _caminho := PackedVector3Array()
var _i := 0
var _prop: MeshInstance3D
var _t_gesto := 0.0
var escondido := false
var _par: Civil = null


func configurar(c: Estrutura, filho: bool, variante: int) -> void:
	casa = c
	crianca = filho
	var modelo := "civil_b" if variante % 2 == 1 else "civil_a"
	rig = ModelosRTS.rig_unidade(modelo, c.jogador.cor)
	add_child(rig)
	_atualizar_escala()
	position = _ponto_porta() - c.global_position
	_novo_estado()
	_copiar_camadas()


func _ready() -> void:
	_copiar_camadas()


## Mesmas camadas de render da casa (névoa de guerra / tela dividida).
func _copiar_camadas() -> void:
	if casa == null or casa._mascara_visual == 1:
		return
	for f in find_children("*", "VisualInstance3D", true, false):
		(f as VisualInstance3D).layers = maxi(1, casa._mascara_visual)
		f.set_meta("nevoa", true)


func _atualizar_escala() -> void:
	var k := 0.55 + 0.3 * clampf(idade / IDADE_ADULTA, 0.0, 1.0) if crianca else 0.85
	rig.scale = Vector3.ONE * k


func _ponto_porta() -> Vector3:
	return casa.global_position + Vector3(0.3, 0, casa.tam.y * 0.5 + 0.5)


## Chamado pela casa a cada passo da simulação (crescer conta para nascimentos e impostos).
func envelhecer(delta: float) -> void:
	if not crianca:
		return
	idade += delta
	_atualizar_escala()
	if idade >= IDADE_ADULTA:
		crianca = false
		casa.jogador.avisar("Uma criança cresceu e virou morador.", Color("#c8e8a8"))


func _ponto_mesa() -> Vector3:
	return casa.global_position + Vector3(-casa.tam.x * 0.5 - 0.55, 0, casa.tam.y * 0.5 - 0.3)


func _process(delta: float) -> void:
	if casa == null or not is_instance_valid(casa) or not casa.vivo:
		return
	var p := casa.partida
	if p == null or p.pausado or get_tree().paused:
		return
	if escondido:
		t_estado -= delta
		if t_estado <= 0.0 and not _perigo():
			_sair_de_casa()
		return
	if _perigo():
		_esconder()
		return
	t_estado -= delta
	_andar(delta)
	_gestos(delta)
	if t_estado <= 0.0 and _caminho.is_empty():
		_novo_estado()


func _perigo() -> bool:
	for e: Entidade in casa.partida.inimigos_em(casa.global_position, 8.0, casa.time):
		if e is Unidade:
			return true
	return false


func _esconder() -> void:
	escondido = true
	t_estado = 4.0
	visible = false
	_soltar_prop()
	global_position = _ponto_porta()


func _sair_de_casa() -> void:
	escondido = false
	visible = true
	_novo_estado()


## Escolhe a próxima atividade.
func _novo_estado() -> void:
	_soltar_prop()
	_par = null
	var opcoes: Array
	if crianca:
		opcoes = ["brincar", "brincar", "brincar", "passear"]
	else:
		opcoes = ["cafe", "ler", "passear", "conversar", "cafe"]
	estado = opcoes.pick_random()
	match estado:
		"cafe":
			t_estado = randf_range(8.0, 14.0)
			_ir(_ponto_mesa() + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.3, 0.3)))
		"ler":
			t_estado = randf_range(10.0, 16.0)
			_ir(_ponto_perto(2.5))
		"passear":
			t_estado = randf_range(4.0, 8.0)
			_ir(_ponto_perto(6.0))
		"conversar":
			t_estado = randf_range(6.0, 10.0)
			for f in casa.get_children():
				if f is Civil and f != self and not (f as Civil).crianca and not (f as Civil).escondido:
					_par = f
					break
			if _par:
				_ir(_par.global_position + Vector3(0.8, 0, 0))
			else:
				_ir(_ponto_perto(3.0))
		"brincar":
			t_estado = randf_range(3.0, 6.0)
			_ir(_ponto_perto(3.5))


func _ponto_perto(r: float) -> Vector3:
	var mapa := casa.partida.mapa
	for k in 8:
		var a := randf() * TAU
		var d := randf_range(1.5, r) + casa.raio
		var p := casa.global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		if not mapa.bloqueado(Mapa.celula_de(p), casa.time):
			return p
	return _ponto_porta()


func _ir(alvo: Vector3) -> void:
	_caminho = casa.partida.nav.caminho(casa.time, global_position, alvo)
	if _caminho.size() > 24:
		_caminho = PackedVector3Array()
	_i = 0


func _andar(delta: float) -> void:
	if _caminho.is_empty() or _i >= _caminho.size():
		_caminho = PackedVector3Array()
		rig.andando = false
		_chegou()
		return
	var alvo := _caminho[_i]
	var dir := Vector3(alvo.x - global_position.x, 0, alvo.z - global_position.z)
	var vel := VEL_CRIANCA if (crianca and estado == "brincar") else VEL_ADULTO
	if dir.length() < 0.15:
		_i += 1
		return
	var passo := dir.normalized() * minf(vel * delta, dir.length())
	var nova := global_position + passo
	nova.y = Mapa.altura_em(nova)
	global_position = nova
	rig.andando = true
	rig.cadencia = vel / 2.0
	rig.rotation.y = lerp_angle(rig.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 8.0))


func _chegou() -> void:
	match estado:
		"cafe":
			_pegar_prop("caneca", "braco_d")
			_olhar_para(casa.global_position + Vector3(-casa.tam.x * 0.5 - 0.55, 0, 99.0))
		"ler":
			_pegar_prop("livro", "braco_e")
		"conversar":
			if _par and is_instance_valid(_par):
				_olhar_para(_par.global_position)


func _gestos(delta: float) -> void:
	if not _caminho.is_empty():
		return
	_t_gesto -= delta
	if _t_gesto > 0.0:
		return
	match estado:
		"cafe":
			_t_gesto = randf_range(2.5, 4.0)
			rig.tocar(RigVoxel.Estado.BEBER)
		"conversar":
			_t_gesto = randf_range(2.0, 3.5)
			rig.rotation.y += randf_range(-0.4, 0.4)  # vira de leve, como quem conversa
		"brincar":
			_t_gesto = randf_range(0.8, 1.6)
			rig.tocar([RigVoxel.Estado.GIRO, RigVoxel.Estado.ROLAR, RigVoxel.Estado.DISPARO].pick_random())
			_ir(_ponto_perto(3.5))
		_:
			_t_gesto = 3.0


func _olhar_para(p: Vector3) -> void:
	var d := p - global_position
	rig.rotation.y = atan2(d.x, d.z)


func _pegar_prop(nome: String, parte: String) -> void:
	_soltar_prop()
	if not rig.tem_parte(parte):
		return
	_prop = MeshInstance3D.new()
	_prop.mesh = ModelosRTS.malha(nome)
	_prop.position = Vector3(0, -0.45, 0.25)
	rig.no_parte(parte).add_child(_prop)
	_copiar_camadas()


func _soltar_prop() -> void:
	if _prop:
		_prop.queue_free()
		_prop = null


func morrer() -> void:
	if casa and is_instance_valid(casa) and casa.partida:
		Efeitos.poeira(casa.partida, global_position, 0.5)
	queue_free()
