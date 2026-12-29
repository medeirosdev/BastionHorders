class_name Ponte
extends Entidade
## Um vão de ponte do mapa (células PONTE ligadas). Ninguém ataca sozinho:
## só com ordem direta (botão direito na ponte). Ao cair, o terreno volta a ser
## água/abismo, quem estava em cima cai junto e os caminhos mudam. Qualquer
## jogador pode reconstruir pelo preço de CUSTO_RECONSTRUIR.

const HP := 650.0
const CUSTO_RECONSTRUIR := 250
const TEMPO_RECONSTRUIR := 12.0

var celulas: Array[Vector2i] = []
var nivel_ponte: Dictionary = {}   # célula -> nível do tabuleiro
var destruida := false
var reconstruindo := 0.0           # > 0: segundos que faltam
var _quem_reconstroi: Jogador = null


func configurar(p: Partida, cs: Array[Vector2i]) -> void:
	partida = p
	celulas = cs
	tipo = "ponte"
	info = {"nome": "Ponte", "categoria": "ponte"}
	time = 8
	hp_max = HP
	hp = HP
	armadura = "estrutura"
	eh_estrutura = true
	var soma := Vector3.ZERO
	for c in cs:
		soma += Mapa.centro_celula(c)
		nivel_ponte[c] = p.mapa.nivel[p.mapa._i(c)]
	position = soma / cs.size()
	raio = 0.5
	altura_alvo = 0.3
	criar_barra(1.6, 1.0)


## Qualquer time pode mandar atacar a ponte (mas ninguém ataca sem ordem).
func inimigo_de(t: int) -> bool:
	return t >= 0 and not destruida


## Distância até a célula mais perto do vão.
func distancia_borda(p: Vector3) -> float:
	var melhor := INF
	for c in celulas:
		melhor = minf(melhor, Vector2(p.x - (c.x + 0.5), p.z - (c.y + 0.5)).length())
	return melhor - 0.5


func centro() -> Vector3:
	return global_position + Vector3(0, altura_alvo, 0)


func tem(c: Vector2i) -> bool:
	return c in celulas


func passo(delta: float) -> void:
	if partida == null or partida.pausado:
		return
	if reconstruindo > 0.0:
		reconstruindo -= delta
		if reconstruindo <= 0.0:
			_refazer()
	atualizar_barra(false)


func morrer(atacante: Entidade = null) -> void:
	if destruida:
		return
	destruida = true
	vivo = false
	if barra:
		barra.visible = false
	var mudancas: Array = []
	for c in celulas:
		var sob: Array = partida.mapa.sob_ponte.get(c, [Mapa.Terreno.AGUA, 0])
		mudancas.append([c, sob[0], sob[1], false])
	# quem está em cima cai
	for u: Unidade in partida.unidades.duplicate():
		if u.vivo and not u.voa and Mapa.celula_de(u.global_position) in celulas:
			u.morrer(atacante)
	partida.mapa.alterar_terreno(mudancas)
	for c in celulas:
		Efeitos.poeira(partida, Mapa.centro_celula(c), 1.2)
	partida.tocar_som("morte_desmoronar", global_position, 2.0)
	for j in partida.jogadores:
		if j.humano:
			j.avisar("Uma ponte desabou!", Color("#ffb07a"))


func pode_reconstruir() -> bool:
	return destruida and reconstruindo <= 0.0


func reconstruir(j: Jogador) -> String:
	if not pode_reconstruir():
		return "A ponte não está caída"
	if not j.gastar(CUSTO_RECONSTRUIR):
		return "Ouro insuficiente"
	reconstruindo = TEMPO_RECONSTRUIR
	_quem_reconstroi = j
	return ""


func _refazer() -> void:
	var mudancas: Array = []
	for c in celulas:
		mudancas.append([c, Mapa.Terreno.PONTE, nivel_ponte[c], true])
	partida.mapa.alterar_terreno(mudancas)
	destruida = false
	vivo = true
	hp = hp_max
	if _quem_reconstroi and _quem_reconstroi.humano:
		_quem_reconstroi.avisar("Ponte reconstruída.", Color("#bfffc8"))
