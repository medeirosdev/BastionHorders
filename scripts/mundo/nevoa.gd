class_name Nevoa
extends RefCounted
## Névoa de guerra por time (aliados dividem a visão), só para times com
## jogador humano. Cada célula está: visível agora, já explorada ou nunca vista.
##
## A cada atualização: carimba círculos de visão das unidades e prédios do
## time, acumula o explorado e monta uma imagem LA8 suavizada (L = quanto se
## vê; A = 255 - L), usada pelo efeito de tela da névoa e por cima do minimapa.
## Também decide, entidade por entidade, para quais câmeras ela aparece: cada
## jogador tem uma camada de render própria, então na tela dividida cada um só
## vê os inimigos que o seu time enxerga.

const PERIODO := 0.16
const VALOR_EXPLORADO := 105
const VALOR_VISIVEL := 255
const PASSO_SUAVE := 70  # quanto o valor exibido anda por atualização (fade)

var partida: Partida
var mapa: Mapa
var times: Array[int] = []  # times com humanos
var visivel: Dictionary = {}  # time -> PackedByteArray (1 = vê agora)
var explorado: Dictionary = {}  # time -> PackedByteArray
var exibido: Dictionary = {}  # time -> PackedByteArray (0..255, suavizado)
var textura: Dictionary = {}  # time -> ImageTexture (LA8)
var _dados: Dictionary = {}  # time -> PackedByteArray (LA8 intercalado)
var _mascara_time: Dictionary = {}  # time -> bits das camadas dos humanos do time
var _circulos: Dictionary = {}  # raio -> PackedInt32Array (dx, dz alternados)
var _t := 0.0


func _init(p: Partida) -> void:
	partida = p
	mapa = p.mapa
	var n := mapa.largura * mapa.altura
	for j in p.jogadores:
		if not j.humano:
			continue
		if not times.has(j.time):
			times.append(j.time)
			var v := PackedByteArray()
			v.resize(n)
			visivel[j.time] = v
			explorado[j.time] = v.duplicate()
			exibido[j.time] = v.duplicate()
			var d := PackedByteArray()
			d.resize(n * 2)
			for i in n:
				d[i * 2 + 1] = 255
			_dados[j.time] = d
			textura[j.time] = ImageTexture.create_from_image(Image.create_from_data(mapa.largura, mapa.altura, false, Image.FORMAT_LA8, d))
			_mascara_time[j.time] = 0
		_mascara_time[j.time] = int(_mascara_time[j.time]) | (1 << (Partida.camada_privada(j.idx) - 1))
	atualizar(true)


func ativa() -> bool:
	return not times.is_empty()


func processar(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = PERIODO
		atualizar(false)


## O `time` vê a célula agora? (times sem névoa veem tudo)
func ve(time: int, c: Vector2i) -> bool:
	if not visivel.has(time):
		return true
	if not mapa.dentro(c):
		return false
	return (visivel[time] as PackedByteArray)[c.y * mapa.largura + c.x] == 1


## A entidade aparece para o `time`? (mesma regra das camadas de render)
func entidade_visivel(e: Entidade, time: int) -> bool:
	if not visivel.has(time) or e.time == time or e.time < 0:
		return true
	if e.escondida():
		return false
	if e is Ponte:
		return true
	if e.eh_estrutura:
		var es := e as Estrutura
		return ve(time, es.celula) or ve(time, es.celula + es.tam - Vector2i.ONE) or ve(time, es.celula + es.tam / 2)
	return ve(time, Mapa.celula_de(e.global_position))


func atualizar(imediato: bool) -> void:
	var lg := mapa.largura
	var n := lg * mapa.altura
	for t in times:
		var vis: PackedByteArray = visivel[t]
		vis.fill(0)
		for j in partida.jogadores:
			if j.time != t:
				continue
			for u: Unidade in j.unidades:
				if u.vivo:
					_carimbar(vis, Mapa.celula_de(u.global_position), int(u.visao_efetiva() + 1.5))
			for e: Estrutura in j.estruturas:
				if e.vivo:
					var r := 5 + maxi(e.tam.x, e.tam.y) / 2
					if e.construida:
						r = maxi(r, int(e.info.get("alcance_ataque", e.info.get("alcance", 0.0))) + 2)
						if e.info["categoria"] == "base" or e.tipo == "fortaleza":
							r += 3
					_carimbar(vis, e.celula + e.tam / 2, r)
		for r: Reliquia in partida.reliquias:
			if r.dono == t:
				_carimbar(vis, Mapa.celula_de(r.global_position), 9 if r.tipo == "visao" else 4)
		var exp: PackedByteArray = explorado[t]
		var exi: PackedByteArray = exibido[t]
		var dados: PackedByteArray = _dados[t]
		for i in n:
			var alvo := 0
			if vis[i] == 1:
				exp[i] = 1
				alvo = VALOR_VISIVEL
			elif exp[i] == 1:
				alvo = VALOR_EXPLORADO
			var atual := exi[i]
			if atual != alvo:
				if imediato:
					atual = alvo
				elif atual < alvo:
					atual = mini(alvo, atual + PASSO_SUAVE)
				else:
					atual = maxi(alvo, atual - PASSO_SUAVE)
				exi[i] = atual
				dados[i * 2] = atual
				dados[i * 2 + 1] = 255 - atual
		(textura[t] as ImageTexture).update(Image.create_from_data(lg, mapa.altura, false, Image.FORMAT_LA8, dados))
	_atualizar_entidades()


func _carimbar(vis: PackedByteArray, c: Vector2i, raio: int) -> void:
	var offs: PackedInt32Array = _circulos.get(raio, PackedInt32Array())
	if offs.is_empty():
		for dz in range(-raio, raio + 1):
			for dx in range(-raio, raio + 1):
				if dx * dx + dz * dz <= raio * raio + raio:
					offs.append(dx)
					offs.append(dz)
		_circulos[raio] = offs
	var lg := mapa.largura
	var al := mapa.altura
	# círculo inteiro dentro do mapa: sem checar borda
	var dentro := c.x - raio >= 0 and c.y - raio >= 0 and c.x + raio < lg and c.y + raio < al
	var base := c.y * lg + c.x
	var k := 0
	var tam := offs.size()
	if dentro:
		while k < tam:
			vis[base + offs[k + 1] * lg + offs[k]] = 1
			k += 2
	else:
		while k < tam:
			var x := c.x + offs[k]
			var z := c.y + offs[k + 1]
			if x >= 0 and z >= 0 and x < lg and z < al:
				vis[z * lg + x] = 1
			k += 2


## Camadas de render de cada entidade: aparece para os times que a veem.
func _atualizar_entidades() -> void:
	for e: Entidade in partida.unidades:
		aplicar(e)
	for e: Entidade in partida.estruturas:
		aplicar(e)


func aplicar(e: Entidade) -> void:
	if not is_instance_valid(e):
		return
	var mascara := 0
	for t in times:
		var ve_agora := false
		if e.time == t:
			ve_agora = true
		elif e.escondida():
			ve_agora = false
		elif e.eh_estrutura:
			# prédio inimigo: só enquanto alguma célula dele está à vista
			var es := e as Estrutura
			ve_agora = ve(t, es.celula) or ve(t, es.celula + es.tam - Vector2i.ONE) \
				or ve(t, es.celula + es.tam / 2)
		else:
			ve_agora = ve(t, Mapa.celula_de(e.global_position))
		if ve_agora:
			mascara |= int(_mascara_time[t])
	e.aplicar_mascara_visual(mascara)
