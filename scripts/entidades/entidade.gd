class_name Entidade
extends Node3D
## Base de tudo que tem vida no campo: unidades, estruturas e minas.

signal morreu(e: Entidade)

var partida: Partida
## Identificador estável (o mesmo nas duas máquinas): comandos de rede usam ele.
var nid := 0
var jogador: Jogador  # null = neutro (minas)
var time := -1
var tipo := ""
var info: Dictionary = {}
var hp := 1.0
var hp_max := 1.0
var armadura := "leve"
var raio := 0.4
var vivo := true
var eh_estrutura := false
## Redução de dano vinda de auras (Torre do Sino); expira sozinha.
var protecao := 0.0
var _t_protecao := 0.0
## Lentidão (fração da velocidade perdida) e quanto tempo ainda dura.
var lento := 0.0
var _t_lento := 0.0
## Barra de vida (billboard) e momento do último dano.
var barra: MeshInstance3D
var t_ultimo_dano := -100.0
## Altura do "peito" para mirar projéteis.
var altura_alvo := 0.6
## Névoa: máscara de camadas atual (1 = padrão, sem névoa).
var _mascara_visual := 1


## Aparece só nas câmeras dos bits de `mascara` (névoa de guerra). Com 0
## (nenhum time humano vê) some de vez: não desenha, não faz sombra e não
## anima. Nós já numa camada privada (anéis de seleção, bandeira) ficam como estão.
func aplicar_mascara_visual(mascara: int) -> void:
	if mascara == _mascara_visual:
		return
	var antes := _mascara_visual
	_mascara_visual = mascara
	visible = mascara != 0
	_ao_mudar_visibilidade(mascara != 0)
	if mascara == 0:
		return
	if antes == 0 and has_meta("mascara_layers") and int(get_meta("mascara_layers")) == mascara:
		return
	set_meta("mascara_layers", mascara)
	for f in find_children("*", "VisualInstance3D", true, false):
		var vi := f as VisualInstance3D
		if vi.has_meta("privado"):
			continue
		if vi.layers != 1 and not vi.has_meta("nevoa"):
			vi.set_meta("privado", true)
			continue
		vi.set_meta("nevoa", true)
		vi.layers = mascara


## Ganchos para subclasses (ex.: parar a animação quando ninguém vê).
func _ao_mudar_visibilidade(_visivel: bool) -> void:
	pass


func passavel_para(_t: int) -> bool:
	return false


## Escondida do inimigo (armadilhas ainda não descobertas).
func escondida() -> bool:
	return false


func centro() -> Vector3:
	return global_position + Vector3(0, altura_alvo, 0)


## Distância de um ponto até a borda da entidade (no plano XZ).
func distancia_borda(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() - raio


func inimigo_de(t: int) -> bool:
	return time >= 0 and t >= 0 and time != t


func aplicar_protecao(valor: float, duracao := 1.3) -> void:
	protecao = maxf(protecao, valor)
	_t_protecao = duracao


func aplicar_lento(valor: float, duracao: float) -> void:
	lento = maxf(lento, valor)
	_t_lento = maxf(_t_lento, duracao)


func atualizar_efeitos(delta: float) -> void:
	if _t_protecao > 0.0:
		_t_protecao -= delta
		if _t_protecao <= 0.0:
			protecao = 0.0
	if _t_lento > 0.0:
		_t_lento -= delta
		if _t_lento <= 0.0:
			lento = 0.0


## Aplica dano já com o multiplicador de armadura. Devolve o dano causado.
func receber_dano(qtd: float, tipo_dano: String, atacante: Entidade = null) -> float:
	if not vivo or qtd <= 0.0:
		return 0.0
	var mult := Dados.multiplicador(tipo_dano, armadura) * (1.0 - protecao)
	var d := qtd * mult
	hp -= d
	t_ultimo_dano = partida.tempo if partida else 0.0
	_ao_levar_dano(d, atacante)
	if hp <= 0.0:
		hp = 0.0
		morrer(atacante)
	return d


func curar(qtd: float) -> float:
	if not vivo or hp >= hp_max:
		return 0.0
	var antes := hp
	hp = minf(hp_max, hp + qtd)
	return hp - antes


func _ao_levar_dano(_d: float, _atacante: Entidade) -> void:
	pass


func definir_selecao(_sim: bool) -> void:
	pass


func morrer(_atacante: Entidade = null) -> void:
	if not vivo:
		return
	vivo = false
	morreu.emit(self)


# --- Barra de vida ----------------------------------------------------------------

static var _malha_barra: QuadMesh
static var _mat_barra: ShaderMaterial


func criar_barra(largura: float, altura_barra: float) -> void:
	if _malha_barra == null:
		_malha_barra = QuadMesh.new()
		_malha_barra.size = Vector2(1, 0.12)
		_mat_barra = ShaderMaterial.new()
		_mat_barra.shader = load("res://assets/shaders/barra_vida.gdshader")
	barra = MeshInstance3D.new()
	barra.mesh = _malha_barra
	barra.material_override = _mat_barra
	barra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barra.position = Vector3(0, altura_barra, 0)
	barra.scale = Vector3(largura, 1, 1)
	barra.visible = false
	add_child(barra)


func atualizar_barra(selecionado: bool) -> void:
	if barra == null:
		return
	var mostrar := vivo and (selecionado or (hp < hp_max and partida.tempo - t_ultimo_dano < 6.0) or hp < hp_max * 0.5)
	barra.visible = mostrar
	if mostrar:
		barra.set_instance_shader_parameter("fracao", hp / hp_max)
		var cor := jogador.cor if jogador else Color.GRAY
		barra.set_instance_shader_parameter("cor_time", cor)
