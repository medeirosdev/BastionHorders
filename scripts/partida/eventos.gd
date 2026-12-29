class_name Eventos
extends RefCounted
## Eventos aleatórios da partida: meteoro (cai e deixa uma mina temporária),
## praga (as casas adoecem) e o mercador viajante. Sorteados pelo partida.rng
## e rodando no passo da simulação, então são iguais nas duas máquinas da rede.

const PRIMEIRO := 210.0
const INTERVALO := Vector2(150.0, 230.0)
const AVISO_METEORO := 9.0
const VIDA_MINA_METEORO := 300.0
const OURO_METEORO := 3000
const DURACAO_PRAGA := 90.0
const RAIO_PROTECAO_PRAGA := 10.0

var partida: Partida
var praga := 0.0                 # segundos de praga restantes (0 = sem praga)
var mercador: Mercador
var _t := PRIMEIRO
var _ultimo := ""
var _quedas: Array = []          # [{"pos": Vector3, "t": float, "anel": MeshInstance3D}]
var _minas: Array = []           # [Mina, segundos restantes]
var _teste := false              # --evento: a câmera vai até o evento (só para capturas)


func _init(p: Partida) -> void:
	partida = p
	# teste: --evento=meteoro|praga|mercador dispara aos 5 s
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--evento="):
			_t = 5.0
			_ultimo = "!" + a.split("=")[1]
			_teste = true


func processar(dt: float) -> void:
	if partida.terminou:
		return
	_t -= dt
	if _t <= 0.0:
		_t = partida.rng.randf_range(INTERVALO.x, INTERVALO.y)
		_sortear()
	if praga > 0.0:
		praga -= dt
		if praga <= 0.0:
			praga = 0.0
			_avisar_todos("A praga passou. As casas voltaram ao normal.", Color("#bfe8a0"))
	for q: Dictionary in _quedas.duplicate():
		q["t"] = float(q["t"]) - dt
		var anel: MeshInstance3D = q["anel"]
		if is_instance_valid(anel):
			var k := 1.0 + 0.15 * sin(partida.tempo * 8.0)
			anel.scale = Vector3(k, 1, k)
		if float(q["t"]) <= 0.0:
			_quedas.erase(q)
			if is_instance_valid(anel):
				anel.queue_free()
			_impacto(q["pos"])
	for par: Array in _minas.duplicate():
		var m: Mina = par[0]
		if not is_instance_valid(m):
			_minas.erase(par)
			continue
		par[1] = float(par[1]) - dt
		if float(par[1]) <= 0.0 or m.ouro <= 0:
			_minas.erase(par)
			_desfazer_mina(m)
	if mercador:
		mercador.passo(dt)
		if mercador.restante <= 0.0:
			_avisar_todos("O mercador viajante foi embora.", Color("#ffe6a0"))
			Efeitos.poeira(partida, mercador.global_position, 1.4)
			mercador.vivo = false
			for a: AreaJogador in partida.areas:
				a.entidade_morreu(mercador)
			mercador.queue_free()
			mercador = null


func _sortear() -> void:
	var opcoes := ["meteoro", "praga", "mercador"]
	if _ultimo.begins_with("!"):
		var forcado := _ultimo.substr(1)
		_ultimo = forcado
		_disparar(forcado)
		return
	opcoes.erase(_ultimo)
	if mercador:
		opcoes.erase("mercador")
	if not _tem_casas():
		opcoes.erase("praga")
	if opcoes.is_empty():
		return
	var e: String = opcoes[partida.rng.randi() % opcoes.size()]
	_ultimo = e
	_disparar(e)


func _disparar(e: String) -> void:
	match e:
		"meteoro": _meteoro()
		"praga": _praga()
		"mercador": _mercador()


func _tem_casas() -> bool:
	for j in partida.jogadores:
		for est: Estrutura in j.estruturas:
			if est.vivo and est.info.get("casa", false):
				return true
	return false


func _avisar_todos(txt: String, cor: Color, pos := Vector3.INF) -> void:
	for j in partida.jogadores:
		if j.humano:
			j.avisar(txt, cor, pos)
	if _teste and pos != Vector3.INF:
		for a: AreaJogador in partida.areas:
			a.foco = pos


## Ponto justo: longe das bases e mais ou menos à mesma distância dos dois times.
func _ponto_justo(tam: Vector2i, longe_minas: float) -> Vector2i:
	var mapa := partida.mapa
	var bases: Array = []
	for j in partida.jogadores:
		var f := j.fortaleza()
		if f:
			bases.append([j.time, f.global_position])
	var melhor := Vector2i(-1, -1)
	var melhor_nota := INF
	for k in 70:
		var c := Vector2i(partida.rng.randi_range(8, mapa.largura - 9), partida.rng.randi_range(8, mapa.altura - 9))
		if not mapa.area_livre(c - Vector2i.ONE, tam + Vector2i(2, 2)):
			continue
		var p := Vector3(c.x + tam.x * 0.5, 0, c.y + tam.y * 0.5)
		var perto_mina := false
		for m: Mina in partida.minas:
			if m.distancia_borda(p) < longe_minas:
				perto_mina = true
				break
		if perto_mina:
			continue
		var d := [INF, INF]
		var muito_perto := false
		for b: Array in bases:
			var dist := p.distance_to(b[1])
			if dist < 18.0:
				muito_perto = true
			var t := clampi(int(b[0]), 0, 1)
			d[t] = minf(d[t], dist)
		if muito_perto:
			continue
		var nota: float
		if partida.sobrevivencia:
			nota = d[0] * 0.5  # sobrevivência: perto dos defensores (mas não em cima)
		else:
			nota = absf(d[0] - d[1]) + absf(d[0] - mapa.largura * 0.45) * 0.3
		if nota < melhor_nota:
			melhor_nota = nota
			melhor = c
	return melhor


# --- Meteoro ------------------------------------------------------------------------------

func _meteoro() -> void:
	var c := _ponto_justo(Mina.TAM, 8.0)
	if c.x < 0:
		return
	var pos := Mapa.centro_celula(c + Vector2i.ONE)
	var anel := Efeitos.criar_anel(7.0, Color("#ff6a3a"), 0.75, 1)
	partida.mundo.add_child(anel)
	anel.global_position = pos + Vector3(0, 0.08, 0)
	_quedas.append({"pos": pos, "t": AVISO_METEORO, "anel": anel})
	_avisar_todos("Um meteoro vai cair! Depois, a cratera vira uma mina rica por 5 minutos.", Color("#ff9a5a"), pos)


func _impacto(pos: Vector3) -> void:
	Efeitos.raio(partida, pos + Vector3(-6, 30, 4), pos, Color("#ffb070"), 0.35)
	Efeitos.explosao(partida, pos + Vector3(0, 0.4, 0), 3.6, Color("#ff7a3a"))
	Efeitos.poeira(partida, pos, 3.0)
	partida.tocar_som("explosao_bolsa", pos, 4.0)
	for e: Entidade in partida._entidades_em(pos, 4.0):
		if not e.vivo or e.distancia_borda(pos) > 3.5:
			continue
		if e is Unidade and (e as Unidade).guarnicao == null:
			e.receber_dano(140.0, "magico", null)
		elif e is Estrutura:
			e.receber_dano(320.0, "cerco", null)
	var c := Mapa.celula_de(pos) - Vector2i.ONE
	if not partida.mapa.area_livre(c, Mina.TAM):
		return
	var m := partida.criar_mina(c + Vector2i.ONE, OURO_METEORO, true)
	_minas.append([m, VIDA_MINA_METEORO])
	_avisar_todos("O meteoro caiu: uma mina de %d de ouro surgiu na cratera!" % OURO_METEORO, Color("#ffd870"), pos)


func _desfazer_mina(m: Mina) -> void:
	Efeitos.poeira(partida, m.global_position, 2.0)
	partida.remover_mina(m)


# --- Praga -------------------------------------------------------------------------------

func _praga() -> void:
	praga = DURACAO_PRAGA
	var doentes := 0
	for j in partida.jogadores:
		for est: Estrutura in j.estruturas:
			if not est.vivo or not est.construida or not est.info.get("casa", false) or casa_protegida(est):
				continue
			# um adulto de cada casa cheia não resiste
			var adultos := est.moradores().filter(func(c: Civil) -> bool: return not c.crianca)
			if adultos.size() >= 3:
				var c: Civil = adultos[0]
				est.remove_child(c)
				c.queue_free()
				doentes += 1
	_avisar_todos("Uma praga atingiu as casas: impostos caem 60%% e ninguém nasce por %d s. Casas perto de um Santuário ficam protegidas." % int(DURACAO_PRAGA), Color("#b8e86a"))


## Casa perto de um Santuário do dono escapa da praga.
func casa_protegida(casa: Estrutura) -> bool:
	for e: Estrutura in casa.jogador.estruturas:
		if e.vivo and e.construida and e.tipo == "santuario" and e.global_position.distance_to(casa.global_position) <= RAIO_PROTECAO_PRAGA:
			return true
	return false


func casa_doente(casa: Estrutura) -> bool:
	return praga > 0.0 and not casa_protegida(casa)


# --- Mercador -----------------------------------------------------------------------------

func _mercador() -> void:
	var c := _ponto_justo(Vector2i(3, 3), 3.0)
	if c.x < 0:
		return
	mercador = Mercador.new()
	partida.mundo.add_child(mercador)
	mercador.configurar(partida, Mapa.centro_celula(c + Vector2i.ONE))
	partida.registrar(mercador)
	_avisar_todos("Um mercador viajante chegou! Leve uma tropa até ele e clique nele para comprar. Fica %d s." % int(Mercador.DURACAO), Color("#ffe6a0"), mercador.global_position)


func comprar(j: Jogador, item: String) -> String:
	if mercador == null:
		return "Não há mercador no mapa"
	return mercador.comprar(j, item)
