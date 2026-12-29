class_name Mapa
extends Node3D
## Grade do campo de batalha: terreno, relevo, ocupação por estruturas e o visual.
##
## 1 célula = 1 m. A célula (x, z) ocupa [x, x+1] × [z, z+1] no mundo. O chão
## tem níveis (planaltos) de ALTURA_NIVEL metros; rampas ligam os níveis e
## pontes atravessam rios e abismos. As células na beira de um planalto viram
## penhasco: não dá para andar nem construir nelas.
##
## O mapa é gerado num quadrante e espelhado nos dois eixos, então todos os
## cantos são iguais (justo para 1v1 e 2v2). Depois os caminhos entre bases,
## centro e expansões são cavados, criando pontes e rampas onde precisam.

enum Terreno { GRAMA, AGUA, ROCHA, ARVORE, PONTE, ABISMO, RAMPA, LAVA }

const CHUNK := 16
const VOXEL := 0.5  # 2 voxels por célula no terreno
const ALTURA_NIVEL := 1.5  # 3 voxels
const DEGRAU_MAX := 0.8  # diferença de altura entre vizinhas acima disso é penhasco

const TIPOS := {
	"vale": {"nome": "Vale Verde", "bioma": "verde", "desc": "Campos abertos, colinas e lagos."},
	"rio": {"nome": "Rio das Pontes", "bioma": "outono", "desc": "Um rio corta o mapa: as pontes viram gargalos."},
	"planaltos": {"nome": "Planaltos", "bioma": "verde", "desc": "Bases no alto, rampas e fendas com pontes."},
	"montanhas": {"nome": "Passo Nevado", "bioma": "neve", "desc": "Cordilheiras com passagens estreitas."},
	"canion": {"nome": "Cânion Rubro", "bioma": "deserto", "desc": "Mesas de pedra, abismos e pontes."},
	"ilhas": {"nome": "Arquipélago", "bioma": "tropical", "desc": "Ilhas ligadas por pontes."},
	"vulcao": {"nome": "Caldeira de Brasa", "bioma": "cinzas", "desc": "Um vulcão no meio: a lava fecha caminhos e deixa minas ricas."},
}
const ORDEM_TIPOS := ["vale", "rio", "planaltos", "montanhas", "canion", "ilhas", "vulcao"]

const BIOMAS := {
	"verde": {"grama_a": "#557f3a", "grama_b": "#6a9444", "terra": "#6b5236", "estrada": "#8a7048",
		"rocha": "#7d7870", "rocha_b": "#6a655e", "areia": "#b8a878", "agua": Color(0.25, 0.55, 0.75, 0.72),
		"arvores": ["arvore_0", "arvore_1", "pinheiro_0", "pinheiro_1"], "flores": ["flor_0", "flor_1", "capim"], "neve": false},
	"outono": {"grama_a": "#6d7a38", "grama_b": "#8a8a40", "terra": "#6b4a30", "estrada": "#8e6e44",
		"rocha": "#7a7068", "rocha_b": "#665c54", "areia": "#a89870", "agua": Color(0.22, 0.48, 0.62, 0.75),
		"arvores": ["outono_0", "outono_1", "outono_2", "arvore_2", "pinheiro_0"], "flores": ["flor_1", "capim"], "neve": false},
	"neve": {"grama_a": "#e4ecf0", "grama_b": "#cfdbe2", "terra": "#7a6a5a", "estrada": "#a09080",
		"rocha": "#7a7e86", "rocha_b": "#62666e", "areia": "#d0d4d8", "agua": Color(0.7, 0.85, 0.95, 0.9),
		"arvores": ["pinheiro_neve_0", "pinheiro_neve_1", "pinheiro_0"], "flores": ["capim_neve"], "neve": true},
	"deserto": {"grama_a": "#c8a468", "grama_b": "#d6b47a", "terra": "#9a5a38", "estrada": "#b08858",
		"rocha": "#a85a3a", "rocha_b": "#8a4a30", "areia": "#dcc08a", "agua": Color(0.2, 0.55, 0.6, 0.75),
		"arvores": ["cacto_0", "cacto_1", "arvore_seca"], "flores": ["capim_seco"], "neve": false},
	"tropical": {"grama_a": "#4f9a3a", "grama_b": "#66ae44", "terra": "#7a5a36", "estrada": "#c0a870",
		"rocha": "#7a7a70", "rocha_b": "#66665e", "areia": "#e8d49a", "agua": Color(0.15, 0.65, 0.75, 0.7),
		"arvores": ["palmeira_0", "palmeira_1", "arvore_0"], "flores": ["flor_0", "flor_2", "capim"], "neve": false},
	"cinzas": {"grama_a": "#6e6458", "grama_b": "#807260", "terra": "#4e3a2e", "estrada": "#8a6a4c",
		"rocha": "#544a46", "rocha_b": "#3e3634", "areia": "#7a6a58", "agua": Color(0.22, 0.4, 0.45, 0.8),
		"arvores": ["arvore_seca", "pinheiro_0", "arvore_seca"], "flores": ["capim_seco"], "neve": false},
}

## Mapa em jogo (para as consultas estáticas de altura).
static var atual: Mapa

var largura := 96
var altura := 96
var semente := 0
var tipo := "vale"
var bioma: Dictionary = BIOMAS["verde"]
var terreno := PackedByteArray()
var nivel := PackedByteArray()
var alt := PackedFloat32Array()  # altura do chão no centro de cada célula
var caminhavel := PackedByteArray()
var estrada := PackedByteArray()  # trilha de terra (só visual)
var alt_rocha := PackedByteArray()  # altura extra das rochas/montanhas, em voxels
## Vector2i -> [terreno original, nivel original] embaixo de cada ponte.
var sob_ponte: Dictionary = {}
## Inverno: rios, lagos e fossos congelados (dá para andar por cima; barcos param).
var congelado := false
## Vector2i -> Estrutura (cada célula ocupada aponta para a estrutura dona).
var ocupante: Dictionary = {}
## Centros (em células) das bases iniciais, por índice de jogador.
var bases: Array[Vector2i] = []
## Minas de ouro: posições (célula do centro) e ouro inicial.
var minas_geradas: Array = []  # [Vector2i, ouro]

var _ruido := FastNoiseLite.new()
var _ruido2 := FastNoiseLite.new()
var _ruido3 := FastNoiseLite.new()
var _arvores: Array = []  # [Vector3 posição, nome, escala, giro]
var _mat_agua: ShaderMaterial
var _topos := PackedInt32Array()  # topo de cada coluna de voxels (com borda de 1), calculado uma vez

signal celula_mudou(c: Vector2i)
## O terreno mudou no meio da partida (fosso cavado, ponte caída): minimapa refaz.
signal terreno_alterado


func _init() -> void:
	atual = self


const TAMANHOS := {"normal": [96, 112], "grande": [128, 144], "enorme": [160, 176]}  # [1v1, 2v2]
const NOMES_TAMANHO := {"normal": "Normal", "grande": "Grande", "enorme": "Enorme"}
const ORDEM_TAMANHOS := ["normal", "grande", "enorme"]


func gerar(sem: int, n_jogadores: int, dois_contra_dois: bool, tipo_mapa := "vale", tamanho := "grande") -> void:
	tipo = tipo_mapa if TIPOS.has(tipo_mapa) else "vale"
	bioma = BIOMAS[TIPOS[tipo]["bioma"]]
	var tams: Array = TAMANHOS.get(tamanho, TAMANHOS["grande"])
	largura = tams[1] if dois_contra_dois or n_jogadores > 2 else tams[0]
	altura = largura
	# Tenta algumas sementes até todas as bases e minas se alcançarem.
	for tentativa in 8:
		_gerar(sem + tentativa * 1013, dois_contra_dois)
		if _tudo_conectado():
			break
		print("mapa: semente %d sem conexão, tentando outra" % semente)
	_espalhar_enfeites()


func _gerar(sem: int, dois_contra_dois: bool) -> void:
	semente = sem
	seed(sem)
	_ruido.seed = sem
	_ruido.frequency = 0.09
	_ruido2.seed = sem + 77
	_ruido2.frequency = 0.05
	_ruido3.seed = sem + 191
	_ruido3.frequency = 0.035
	var n := largura * altura
	terreno.resize(n)
	terreno.fill(Terreno.GRAMA)
	nivel.resize(n)
	nivel.fill(0)
	alt.resize(n)
	caminhavel.resize(n)
	estrada.resize(n)
	estrada.fill(0)
	alt_rocha.resize(n)
	sob_ponte.clear()

	# Bases: time 0 embaixo (z alto), time 1 em cima. Em 1v1, cantos opostos.
	var m := 14
	var sul := altura - m - 1
	var leste := largura - m - 1
	if dois_contra_dois:
		bases = [Vector2i(m, sul), Vector2i(m, m), Vector2i(leste, sul), Vector2i(leste, m)]
	else:
		bases = [Vector2i(m, sul), Vector2i(leste, m)]

	# Gera um quadrante (o de cima à esquerda, onde a base fica em 14,14) e espelha.
	var meia_l := largura / 2
	var meia_a := altura / 2
	for x in meia_l:
		for z in meia_a:
			var r := _quadrante(x, z, meia_l, dois_contra_dois)
			for c in _espelhos(Vector2i(x, z)):
				terreno[_i(c)] = r.x
				nivel[_i(c)] = r.y

	var centro := Vector2i(meia_l, meia_a)
	var expansoes := [Vector2i(meia_l, 10), Vector2i(meia_l, altura - 11), Vector2i(10, meia_a), Vector2i(largura - 11, meia_a)]
	if largura >= 120:
		# mapas grandes: mais minas entre as bases e as expansões, e no meio do caminho ao centro
		var qx := roundi(meia_l * 0.62)
		var qd := roundi(meia_l * 0.6)
		for base_q in [Vector2i(qx, 12), Vector2i(12, qx), Vector2i(qd + 6, qd - 6)]:
			for c in _espelhos(base_q):
				if not expansoes.has(c):
					expansoes.append(c)
	# Clareiras: bases, centro e expansões ficam planas no nível que já tinham.
	for b in bases:
		_limpar_circulo(b, 10.5)
	_limpar_circulo(centro, 7.0)
	for c in expansoes:
		_limpar_circulo(c, 4.5)

	# Caminhos: cavam passagens, viram pontes sobre água/abismo e rampas nos degraus.
	for b in bases:
		_cavar(b, centro, 2)
	for k in expansoes.size():
		var c: Vector2i = expansoes[k]
		if k < 4:
			_cavar(c, centro, 2)
		else:
			# minas extras (mapas grandes): liga à base ou expansão principal mais próxima
			var alvos: Array = bases + expansoes.slice(0, 4)
			var melhor: Vector2i = alvos[0]
			for a: Vector2i in alvos:
				if Vector2(a).distance_to(Vector2(c)) < Vector2(melhor).distance_to(Vector2(c)):
					melhor = a
			_cavar(melhor, c, 1)
	if dois_contra_dois:
		_cavar(bases[0], bases[2], 2)
		_cavar(bases[1], bases[3], 2)
		_cavar(bases[0], bases[1], 2)
		_cavar(bases[2], bases[3], 2)
	else:
		for b in bases:
			for c in expansoes:
				if Vector2(b).distance_to(Vector2(c)) < largura * 0.55:
					_cavar(b, c, 1)

	# Minas: 2 por base, 4 de expansão nas bordas do meio e 1 rica no centro.
	minas_geradas.clear()
	for b in bases:
		var dx := 1 if b.x < meia_l else -1
		var dz := 1 if b.y < meia_a else -1
		_por_mina(b + Vector2i(dx * 8, -dz * 1), 2500)
		_por_mina(b + Vector2i(-dx * 1, dz * 8), 2500)
	for c in expansoes:
		_por_mina(c, 4000)
	if tipo == "vulcao":
		_limpar_circulo(centro, 9.0)
		for x in range(centro.x - 6, centro.x + 7):
			for z in range(centro.y - 6, centro.y + 7):
				if Vector2(x - centro.x + 0.5, z - centro.y + 0.5).length() < 5.6:
					terreno[_i(Vector2i(x, z))] = Terreno.ROCHA
					nivel[_i(Vector2i(x, z))] = 0
	else:
		_por_mina(centro, 6000)

	_calcular_alturas()


## Terreno e nível de uma célula do quadrante, conforme o tipo do mapa.
func _quadrante(x: int, z: int, meia: int, dois_contra_dois: bool) -> Vector2i:
	var n1 := _ruido.get_noise_2d(x, z)
	var n2 := _ruido2.get_noise_2d(x, z)
	var n3 := _ruido3.get_noise_2d(x, z)
	var d_base := Vector2(x - 14, z - 14).length()
	var d_centro := Vector2(x - meia, z - meia).length()
	var t := Terreno.GRAMA
	var lv := 0
	match tipo:
		"vale":
			if n3 > 0.16 and d_base > 13 and d_centro > 9:
				lv = 2 if n3 > 0.48 and d_base > 18 else 1
			if lv == 0 and n2 > 0.45:
				t = Terreno.AGUA
			elif n1 > 0.38:
				t = Terreno.ARVORE
			elif n1 < -0.55:
				t = Terreno.ROCHA
		"rio":
			var w := 4.0 + 1.8 * sin(x * 0.19 + semente * 0.01) + n2 * 1.5
			if (meia - 0.5 - z) < w and d_centro > 6.5:
				t = Terreno.AGUA
			else:
				if n3 > 0.28 and d_base > 12 and minf(meia - z, meia - x) > 9:
					lv = 1
				if n1 > 0.3:
					t = Terreno.ARVORE
				elif n1 < -0.58:
					t = Terreno.ROCHA
		"planaltos":
			var db := d_base + n2 * 5.0
			if db < 17.0:
				lv = 2
			elif d_centro + n2 * 5.0 > 17.0:
				lv = 1
			if (db > 17.5 and db < 19.5 and n3 > -0.05) or (absf(n3) < 0.035 and d_base > 21 and d_centro > 19):
				t = Terreno.ABISMO
			elif n1 > 0.42:
				t = Terreno.ARVORE
			elif n1 < -0.52:
				t = Terreno.ROCHA
		"montanhas":
			if absf(n3) < 0.13 and d_base > 13 and d_centro > 8 or x < 4 or z < 4:
				t = Terreno.ROCHA
			else:
				if n2 > 0.35 and d_base > 12:
					lv = 1
				if lv == 0 and n2 < -0.5:
					t = Terreno.AGUA
				elif n1 > 0.3:
					t = Terreno.ARVORE
		"canion":
			var nm := _ruido3.get_noise_2d(x * 0.6, z * 0.6)
			lv = 0 if nm < -0.08 else (1 if nm < 0.22 else 2)
			if absf(_ruido2.get_noise_2d(x * 0.5, z * 0.5)) < 0.03 and d_base > 13 and d_centro > 8:
				t = Terreno.ABISMO
			elif n1 > 0.45:
				t = Terreno.ROCHA
			elif n1 < -0.6:
				t = Terreno.ARVORE
		"ilhas":
			var terra := n2 > -0.05 or d_base < 16 or d_centro < 8
			if not terra or x < 3 or z < 3:
				t = Terreno.AGUA
			else:
				if n3 > 0.35 and d_base > 12:
					lv = 1
				if n1 > 0.3:
					t = Terreno.ARVORE
				elif n1 < -0.6:
					t = Terreno.ROCHA
		"vulcao":
			if n3 > 0.3 and d_base > 13 and d_centro > 12:
				lv = 1
			if d_centro < 5.5:
				t = Terreno.ROCHA
			elif lv == 0 and n2 > 0.55 and d_centro > 14:
				t = Terreno.AGUA
			elif n1 > 0.4:
				t = Terreno.ARVORE
			elif n1 < -0.5 and d_centro > 10:
				t = Terreno.ROCHA
	if tipo in ["vale", "rio", "planaltos", "canion", "vulcao"] and (x < 2 or z < 2):
		t = Terreno.ARVORE if tipo != "canion" else Terreno.ROCHA
	return Vector2i(t, lv)


func _i(c: Vector2i) -> int:
	return c.y * largura + c.x


func _espelhos(c: Vector2i) -> Array[Vector2i]:
	var mx := largura - 1 - c.x
	var mz := altura - 1 - c.y
	return [c, Vector2i(mx, c.y), Vector2i(c.x, mz), Vector2i(mx, mz)]


## Deixa um círculo plano e livre, no nível da célula central.
func _limpar_circulo(centro: Vector2i, raio: float) -> void:
	var lv := nivel[_i(centro)]
	for x in range(centro.x - ceili(raio), centro.x + ceili(raio) + 1):
		for z in range(centro.y - ceili(raio), centro.y + ceili(raio) + 1):
			var c := Vector2i(x, z)
			if dentro(c) and Vector2(x - centro.x, z - centro.y).length() <= raio:
				terreno[_i(c)] = Terreno.GRAMA
				nivel[_i(c)] = lv
				sob_ponte.erase(c)


## Cava um caminho de `a` até `b`: abre a mata, põe pontes sobre água e
## abismos e rampas onde o nível muda.
func _cavar(a: Vector2i, b: Vector2i, meia: int) -> void:
	var passos := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var pts: Array[Vector2i] = []
	for i in passos + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / maxf(1.0, passos))
		pts.append(Vector2i(roundi(p.x), roundi(p.y)))
	var nivel_atual := int(nivel[_i(a)])
	for i in pts.size():
		var p := pts[i]
		var t := terreno[_i(p)]
		if t == Terreno.AGUA or t == Terreno.ABISMO or t == Terreno.PONTE:
			if t == Terreno.PONTE:
				nivel_atual = nivel[_i(p)]
			for ox in range(-1, 2):
				for oz in range(-1, 2):
					var c := p + Vector2i(ox, oz)
					if not dentro(c):
						continue
					var tc := terreno[_i(c)]
					if tc == Terreno.AGUA or tc == Terreno.ABISMO:
						sob_ponte[c] = [tc, nivel[_i(c)]]
						terreno[_i(c)] = Terreno.PONTE
						nivel[_i(c)] = nivel_atual
			continue
		var lv := int(nivel[_i(p)])
		if lv != nivel_atual:
			# degrau: rampa dos dois lados da borda, mais longa se subir 2 níveis
			var k := 1 + absi(lv - nivel_atual)
			for j in range(i - k, i + k):
				var q := pts[clampi(j, 0, pts.size() - 1)]
				_marcar_rampa(q, meia + 1.5)
			nivel_atual = lv
		for ox in range(-meia, meia + 1):
			for oz in range(-meia, meia + 1):
				var c := p + Vector2i(ox, oz)
				if not dentro(c):
					continue
				var tc := terreno[_i(c)]
				if tc == Terreno.ARVORE or tc == Terreno.ROCHA:
					terreno[_i(c)] = Terreno.GRAMA
				if absi(ox) + absi(oz) <= 1 and (tc == Terreno.GRAMA or tc == Terreno.ARVORE or tc == Terreno.ROCHA):
					estrada[_i(c)] = 1


func _marcar_rampa(centro: Vector2i, raio: float) -> void:
	for x in range(centro.x - ceili(raio), centro.x + ceili(raio) + 1):
		for z in range(centro.y - ceili(raio), centro.y + ceili(raio) + 1):
			var c := Vector2i(x, z)
			if not dentro(c) or Vector2(x - centro.x, z - centro.y).length() > raio:
				continue
			var tc := terreno[_i(c)]
			if tc == Terreno.GRAMA or tc == Terreno.ARVORE or tc == Terreno.ROCHA:
				terreno[_i(c)] = Terreno.RAMPA


func _por_mina(centro: Vector2i, ouro: int) -> void:
	_limpar_circulo(centro, 3.0)
	minas_geradas.append([centro, ouro * Dados.FATOR_OURO_MINAS])


static func _anda_sobre(t: int) -> bool:
	return t == Terreno.GRAMA or t == Terreno.PONTE or t == Terreno.RAMPA


## Alturas: planos no nível; rampas suavizadas entre os vizinhos (relaxação);
## depois marca os penhascos e calcula a altura das rochas.
func _calcular_alturas() -> void:
	var rampas: Array[int] = []
	for i in terreno.size():
		alt[i] = nivel[i] * ALTURA_NIVEL
		if terreno[i] == Terreno.RAMPA:
			rampas.append(i)
	var viz := [1, -1, largura, -largura]
	for it in 120:
		for i in rampas:
			var soma := 0.0
			var n := 0
			for d: int in viz:
				var k := i + d
				if k < 0 or k >= terreno.size():
					continue
				if (d == 1 or d == -1) and k / largura != i / largura:
					continue
				var tk := terreno[k]
				if _anda_sobre(tk) or tk == Terreno.ARVORE:
					soma += alt[k]
					n += 1
			if n > 0:
				alt[i] = soma / n
	# Penhascos: célula mais alta que uma vizinha por mais de um degrau.
	for z in altura:
		for x in largura:
			var i := z * largura + x
			var ok := _anda_sobre(terreno[i])
			if ok:
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var c := Vector2i(x + dx, z + dz)
						if not dentro(c):
							continue
						var k := _i(c)
						var tk := terreno[k]
						if (_anda_sobre(tk) or tk == Terreno.ARVORE) and alt[k] < alt[i] - DEGRAU_MAX:
							ok = false
			caminhavel[i] = 1 if ok else 0
	# Rochas: altura cresce com a distância até a borda do maciço.
	var dist := PackedInt32Array()
	dist.resize(terreno.size())
	var fila: Array[int] = []
	for i in terreno.size():
		if terreno[i] == Terreno.ROCHA:
			dist[i] = 999
		else:
			dist[i] = 0
			fila.append(i)
	var cab := 0
	while cab < fila.size():
		var i := fila[cab]
		cab += 1
		var x := i % largura
		var z := i / largura
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c: Vector2i = Vector2i(x, z) + d
			if dentro(c) and dist[_i(c)] > dist[i] + 1:
				dist[_i(c)] = dist[i] + 1
				fila.append(_i(c))
	for i in terreno.size():
		if terreno[i] != Terreno.ROCHA:
			alt_rocha[i] = 0
			continue
		var h := VoxelBuilder.aleatorio(Vector3i(i % largura, 7, i / largura), semente)
		if tipo == "montanhas":
			alt_rocha[i] = mini(22, 3 + dist[i] * 3 + int(h * 3.0))
		elif tipo == "vulcao" and Vector2(i % largura - largura / 2 + 0.5, i / largura - altura / 2 + 0.5).length() < 5.6:
			var dc := Vector2(i % largura - largura / 2 + 0.5, i / largura - altura / 2 + 0.5).length()
			alt_rocha[i] = mini(15, 3 + dist[i] * 3 + int(h * 1.5))
			if dc < 2.2:
				alt_rocha[i] = 10 + int(h * 1.5)  # cratera
		else:
			alt_rocha[i] = mini(7, 1 + dist[i] + int(h * 2.5))


## Todas as bases e minas se alcançam andando?
func _tudo_conectado() -> bool:
	var inicio := bases[0]
	if caminhavel[_i(inicio)] == 0:
		return false
	var visto := PackedByteArray()
	visto.resize(terreno.size())
	var fila: Array[Vector2i] = [inicio]
	visto[_i(inicio)] = 1
	var cab := 0
	while cab < fila.size():
		var c := fila[cab]
		cab += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = c + d
			if dentro(v) and visto[_i(v)] == 0 and caminhavel[_i(v)] == 1:
				visto[_i(v)] = 1
				fila.append(v)
	for b in bases:
		if visto[_i(b)] == 0:
			return false
	for mg in minas_geradas:
		var c: Vector2i = mg[0]
		if visto[_i(c + Vector2i(0, 2))] == 0 and visto[_i(c + Vector2i(2, 0))] == 0 \
				and visto[_i(c - Vector2i(0, 2))] == 0 and visto[_i(c - Vector2i(2, 0))] == 0:
			return false
	return true


func _cercada_de_arvores(x: int, z: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if tipo_terreno(Vector2i(x, z) + d) != Terreno.ARVORE:
			return false
	return true


func _espalhar_enfeites() -> void:
	_arvores.clear()
	var arvores: Array = bioma["arvores"]
	var flores: Array = bioma["flores"]
	for z in altura:
		for x in largura:
			var i := z * largura + x
			var t := terreno[i]
			var h := VoxelBuilder.aleatorio(Vector3i(x, 0, z), semente)
			var h2 := VoxelBuilder.aleatorio(Vector3i(x, 1, z), semente)
			var y := alt[i]
			if t == Terreno.ARVORE:
				# miolo da floresta: menos árvores, maiores (bem mais leve de desenhar)
				if _cercada_de_arvores(x, z) and (x + z) % 2 == 1:
					continue
				var grande := 1.35 if _cercada_de_arvores(x, z) else 1.0
				_arvores.append([Vector3(x + 0.5 + (h - 0.5) * 0.3, y, z + 0.5 + (h2 - 0.5) * 0.3),
					arvores[int(h * arvores.size()) % arvores.size()], (0.8 + h * 0.4) * grande, h * TAU])
			elif t == Terreno.GRAMA and caminhavel[i] == 1 and estrada[i] == 0 and h > 0.92:
				_arvores.append([Vector3(x + h2, y, z + fmod(h * 7.3, 1.0)),
					flores[int(h2 * 97.0) % flores.size()], 0.8 + h2 * 0.5, h2 * TAU])


# --- Consultas -------------------------------------------------------------------

func dentro(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < largura and c.y < altura


func tipo_terreno(c: Vector2i) -> int:
	if not dentro(c):
		return Terreno.ROCHA
	return terreno[c.y * largura + c.x]


## Dá para andar aqui (sem contar estruturas)?
func terreno_livre(c: Vector2i) -> bool:
	return dentro(c) and caminhavel[c.y * largura + c.x] == 1


## Dá para construir um prédio aqui? (chão plano: nem rampa nem ponte)
func construivel(c: Vector2i) -> bool:
	return terreno_livre(c) and terreno[c.y * largura + c.x] == Terreno.GRAMA


static func celula_de(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


static func centro_celula(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, altura_celula(c), c.y + 0.5)


static func altura_celula(c: Vector2i) -> float:
	if atual == null or not atual.dentro(c):
		return 0.0
	return atual.alt[c.y * atual.largura + c.x]


## Altura do topo visível da célula: igual a altura_celula, menos nas rochas,
## onde é o alto da montanha (os canos passam por cima dela).
static func topo_celula(c: Vector2i) -> float:
	if atual == null or not atual.dentro(c):
		return 0.0
	if atual.terreno[c.y * atual.largura + c.x] == Terreno.AGUA:
		return maxf(altura_celula(c), atual.nivel_agua(c) + 0.05)  # cano por cima do rio
	if atual.terreno[c.y * atual.largura + c.x] != Terreno.ROCHA:
		return altura_celula(c)
	var h := 0
	for sx in 2:
		for sz in 2:
			h = maxi(h, atual._topo_voxel(c.x * 2 + sx, c.y * 2 + sz))
	return h * VOXEL


## Altura do chão num ponto do mundo (suave nas rampas).
static func altura_em(p: Vector3) -> float:
	if atual == null:
		return 0.0
	return atual._altura(p.x, p.z)


func _altura(x: float, z: float) -> float:
	var c := Vector2i(floori(x), floori(z))
	if not dentro(c):
		return 0.0
	var i := _i(c)
	var ref := alt[i]
	if terreno[i] != Terreno.RAMPA:
		return ref
	var fx := x - 0.5
	var fz := z - 0.5
	var x0 := floori(fx)
	var z0 := floori(fz)
	var tx := fx - x0
	var tz := fz - z0
	var h00 := _alt_vizinha(Vector2i(x0, z0), ref)
	var h10 := _alt_vizinha(Vector2i(x0 + 1, z0), ref)
	var h01 := _alt_vizinha(Vector2i(x0, z0 + 1), ref)
	var h11 := _alt_vizinha(Vector2i(x0 + 1, z0 + 1), ref)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _alt_vizinha(c: Vector2i, ref: float) -> float:
	if not dentro(c):
		return ref
	var i := _i(c)
	var t := terreno[i]
	if (_anda_sobre(t) or t == Terreno.ARVORE) and absf(alt[i] - ref) < 0.9:
		return alt[i]
	return ref


## Bloqueio físico para uma unidade do `time`: terreno, minas e estruturas
## (o portão do próprio time e estacas deixam passar).
func bloqueado(c: Vector2i, time: int) -> bool:
	var e = ocupante.get(c)
	if not terreno_livre(c):
		# ponte levadiça abaixada por cima da água
		return not (e != null and (e as Entidade).info.get("sobre_agua", false) and (e as Entidade).passavel_para(time))
	if e == null:
		return false
	return not (e as Entidade).passavel_para(time)


func ocupar(e: Node, celula: Vector2i, tam: Vector2i) -> void:
	for x in tam.x:
		for z in tam.y:
			var c := celula + Vector2i(x, z)
			ocupante[c] = e
			celula_mudou.emit(c)


func liberar(celula: Vector2i, tam: Vector2i) -> void:
	for x in tam.x:
		for z in tam.y:
			var c := celula + Vector2i(x, z)
			ocupante.erase(c)
			celula_mudou.emit(c)


## A pegada cabe aqui? (terreno e ocupação; unidades não contam). Prédios
## pedem chão plano num nível só; barreiras e canos (`so_plano` falso) podem ir
## em rampas e pontes.
func area_livre(celula: Vector2i, tam: Vector2i, so_plano := true) -> bool:
	var h0 := altura_celula(celula)
	for x in tam.x:
		for z in tam.y:
			var c := celula + Vector2i(x, z)
			if ocupante.has(c):
				return false
			if so_plano:
				if not construivel(c) or absf(altura_celula(c) - h0) > 0.01:
					return false
			elif not terreno_livre(c):
				return false
	return true


## Dá para pôr uma ponte levadiça aqui? (água sem nada em cima, com chão andável
## dos dois lados, numa linha reta)
func cabe_ponte(c: Vector2i) -> bool:
	if not dentro(c) or ocupante.has(c) or tipo_terreno(c) != Terreno.AGUA:
		return false
	var andavel := func(p: Vector2i) -> bool:
		if terreno_livre(p):
			return true
		var o = ocupante.get(p)
		return o != null and (o as Entidade).info.get("sobre_agua", false)
	return (andavel.call(c + Vector2i(1, 0)) and andavel.call(c + Vector2i(-1, 0))) \
		or (andavel.call(c + Vector2i(0, 1)) and andavel.call(c + Vector2i(0, -1)))


## Barcos andam aqui? (água aberta, inclusive embaixo das pontes)
func navegavel(c: Vector2i) -> bool:
	if congelado or not dentro(c):
		return false
	var t := terreno[_i(c)]
	if t == Terreno.AGUA:
		return true
	if t == Terreno.PONTE:
		return (sob_ponte.get(c, [Terreno.ABISMO, 0]) as Array)[0] == Terreno.AGUA
	return false


## Célula de água navegável colada em terra firme, a mais perto de `c` (para o
## barco encostar e desembarcar). (-1, -1) se não houver no raio.
func margem_para_barco(c: Vector2i, raio_max := 10, ignorar_gelo := false) -> Vector2i:
	var melhor := Vector2i(-1, -1)
	var melhor_d := INF
	var gelo := congelado
	if ignorar_gelo:
		congelado = false
	for z in range(c.y - raio_max, c.y + raio_max + 1):
		for x in range(c.x - raio_max, c.x + raio_max + 1):
			var p := Vector2i(x, z)
			if not navegavel(p):
				continue
			var d := Vector2(p - c).length_squared()
			if d >= melhor_d:
				continue
			for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if dentro(p + v) and terreno[_i(p + v)] != Terreno.AGUA and terreno[_i(p + v)] != Terreno.PONTE and terreno_livre(p + v):
					melhor_d = d
					melhor = p
					break
	congelado = gelo
	return melhor


## Altura da superfície da água numa célula (onde o barco boia).
func nivel_agua(c: Vector2i) -> float:
	if not dentro(c):
		return -0.3
	var lv: int = nivel[_i(c)]
	if terreno[_i(c)] == Terreno.PONTE:
		lv = int((sob_ponte.get(c, [Terreno.AGUA, 0]) as Array)[1])
	return lv * ALTURA_NIVEL - 0.3


## Alguma célula colada na pegada (sem os cantos) é água?
func agua_vizinha(celula: Vector2i, tam: Vector2i) -> bool:
	for x in range(-1, tam.x + 1):
		for z in range(-1, tam.y + 1):
			var borda := x == -1 or z == -1 or x == tam.x or z == tam.y
			var canto := (x == -1 or x == tam.x) and (z == -1 or z == tam.y)
			if borda and not canto:
				var c := celula + Vector2i(x, z)
				if dentro(c) and terreno[_i(c)] == Terreno.AGUA:
					return true
	return false


## Inverno: a água vira gelo andável (ou derrete). Células de gelo coladas num
## chão bem mais alto continuam fechadas (seria descer um penhasco).
func congelar(sim: bool) -> void:
	congelado = sim
	for i in terreno.size():
		if terreno[i] != Terreno.AGUA:
			continue
		var c := Vector2i(i % largura, i / largura)
		if ocupante.has(c):
			continue
		var h := nivel[i] * ALTURA_NIVEL - 0.3
		var ok := sim
		if sim:
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var v := c + Vector2i(dx, dz)
					if dentro(v) and caminhavel[_i(v)] == 1 and terreno[_i(v)] != Terreno.AGUA and alt[_i(v)] > h + DEGRAU_MAX:
						ok = false
		caminhavel[i] = 1 if ok else 0
		alt[i] = h if ok else nivel[i] * ALTURA_NIVEL
		celula_mudou.emit(c)
	terreno_alterado.emit()


## Gelo sob esta célula (para avisos e conquistas).
func eh_gelo(c: Vector2i) -> bool:
	return congelado and dentro(c) and terreno[_i(c)] == Terreno.AGUA and caminhavel[_i(c)] == 1


## Troca o terreno de células no meio da partida (fosso, ponte que cai ou é
## refeita) e reconstrói só os pedaços do visual que mudaram.
## `mudancas`: Array de [Vector2i, terreno, nivel, caminhavel(bool)].
func alterar_terreno(mudancas: Array) -> void:
	var r := Rect2i()
	for m: Array in mudancas:
		var c: Vector2i = m[0]
		if not dentro(c):
			continue
		var i := _i(c)
		terreno[i] = m[1]
		nivel[i] = m[2]
		caminhavel[i] = 1 if m[3] else 0
		estrada[i] = 0
		r = Rect2i(c, Vector2i.ONE) if not r.has_area() else r.merge(Rect2i(c, Vector2i.ONE))
	if not r.has_area():
		return
	# enfeites em cima das células que mudaram somem
	_arvores = _arvores.filter(func(a: Array) -> bool:
		var p: Vector3 = a[0]
		var cc := Vector2i(floori(p.x), floori(p.z))
		for m: Array in mudancas:
			if m[0] == cc:
				return false
		return true)
	for m: Array in mudancas:
		celula_mudou.emit(m[0])
	if _topos.is_empty() or get_child_count() == 0:
		terreno_alterado.emit()
		return
	# recalcula os topos dos voxels em volta e refaz os pedaços tocados
	var lv := largura * 2 + 2
	for vz in range(r.position.y * 2 - 3, r.end.y * 2 + 3):
		for vx in range(r.position.x * 2 - 3, r.end.x * 2 + 3):
			if vx >= -1 and vz >= -1 and vx <= largura * 2 and vz <= altura * 2:
				_topos[(vz + 1) * lv + vx + 1] = _topo_voxel(vx, vz)
	var tocados: Dictionary = {}
	var rr := r.grow(2)
	for cx in range(maxi(0, rr.position.x / CHUNK), mini(ceili(float(largura) / CHUNK) - 1, rr.end.x / CHUNK) + 1):
		for cz in range(maxi(0, rr.position.y / CHUNK), mini(ceili(float(altura) / CHUNK) - 1, rr.end.y / CHUNK) + 1):
			tocados[Vector2i(cx, cz)] = true
	for f in get_children():
		if f.has_meta("chunk") and tocados.has(f.get_meta("chunk")):
			f.queue_free()
	if _mat_agua == null:
		_mat_agua = material_agua(bioma)
	for k: Vector2i in tocados:
		_construir_pedaco(k.x, k.y, _mat_agua)
	var grupos: Dictionary = {}
	for a in _arvores:
		var p: Vector3 = a[0]
		var ck := Vector2i(int(p.x) / CHUNK, int(p.z) / CHUNK)
		if not tocados.has(ck):
			continue
		var kk := [ck.x, ck.y, a[1]]
		if not grupos.has(kk):
			grupos[kk] = []
		grupos[kk].append(a)
	for kk: Array in grupos:
		var nome: String = kk[2]
		_multimesh(ModelosRTS.malha(nome), grupos[kk], not (nome.begins_with("flor") or nome.begins_with("capim")), Vector2i(kk[0], kk[1]))
	terreno_alterado.emit()


## Célula livre mais próxima (busca em espiral), para empurrar unidades.
func livre_mais_proxima(c: Vector2i, time: int, raio_max := 12) -> Vector2i:
	if not bloqueado(c, time):
		return c
	for r in range(1, raio_max + 1):
		var melhor := Vector2i(-1, -1)
		var melhor_d := INF
		for x in range(c.x - r, c.x + r + 1):
			for z in range(c.y - r, c.y + r + 1):
				if maxi(absi(x - c.x), absi(z - c.y)) != r:
					continue
				var p := Vector2i(x, z)
				if not bloqueado(p, time):
					var d := Vector2(p - c).length_squared()
					if d < melhor_d:
						melhor_d = d
						melhor = p
		if melhor.x >= 0:
			return melhor
	return c


## Ponto do chão onde um raio (da câmera) bate, marchando sobre o relevo.
func raio_no_chao(o: Vector3, d: Vector3) -> Vector3:
	if d.y > -0.03:
		# raio no horizonte (câmera bem inclinada): um ponto longe à frente
		var h := Vector3(d.x, 0, d.z).normalized()
		return Vector3(o.x, 0, o.z) + h * 250.0
	var topo := 2.0 * ALTURA_NIVEL + 0.5
	var t := (topo - o.y) / d.y
	var p := o + d * maxf(t, 0.0)
	var passo := 0.2
	for k in 80:
		var q := p + d * passo
		if q.y <= _altura(q.x, q.z):
			# refina com bisseção
			var a := p
			var b := q
			for r in 6:
				var mm := (a + b) * 0.5
				if mm.y <= _altura(mm.x, mm.z):
					b = mm
				else:
					a = mm
			return b
		p = q
		if p.y < -1.0:
			break
	var t0 := -o.y / d.y
	return o + d * t0


# --- Visual -------------------------------------------------------------------------

## Monta as malhas do terreno, água e enfeites. Com `regiao`, só os pedaços
## que a tocam (o diorama do menu usa isso para ficar rápido).
func construir_visual(regiao := Rect2i()) -> void:
	for filho in get_children():
		filho.queue_free()
	_mat_agua = material_agua(bioma)
	var mat_agua := _mat_agua
	# topo de todas as colunas de voxels de uma vez (cada voxel consulta 5 vizinhos)
	var lv := largura * 2 + 2
	_topos.resize(lv * (altura * 2 + 2))
	for vz in range(-1, altura * 2 + 1):
		for vx in range(-1, largura * 2 + 1):
			_topos[(vz + 1) * lv + vx + 1] = _topo_voxel(vx, vz)
	for cx in ceili(float(largura) / CHUNK):
		for cz in ceili(float(altura) / CHUNK):
			if regiao.has_area() and not regiao.intersects(Rect2i(cx * CHUNK, cz * CHUNK, CHUNK, CHUNK)):
				continue
			_construir_pedaco(cx, cz, mat_agua)
	_construir_enfeites(regiao)
	_construir_entorno()


func _construir_pedaco(cx: int, cz: int, mat_agua: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _malha_chunk(cx, cz)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON  # penhascos e montanhas fazem sombra
	mi.name = "Chunk_%d_%d" % [cx, cz]
	mi.set_meta("chunk", Vector2i(cx, cz))
	mi.set_instance_shader_parameter("terreno", 1.0)
	add_child(mi)
	if not Partida.desligar.has("agua"):
		var agua := _malha_agua(cx, cz)
		if agua != null:
			var ma := MeshInstance3D.new()
			ma.mesh = agua
			ma.material_override = mat_agua
			ma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ma.set_meta("chunk", Vector2i(cx, cz))
			add_child(ma)


## Chão além das bordas (mata fechada ou mar), para a câmera girada não ver o vazio.
func _construir_entorno() -> void:
	var cor := Color(bioma["grama_a"]).darkened(0.45)
	if tipo == "ilhas":
		cor = Color(bioma["agua"]).darkened(0.2)
	elif tipo == "canion":
		cor = Color(bioma["rocha"]).darkened(0.25)
	elif tipo == "montanhas":
		cor = Color(bioma["rocha"]).lightened(0.25)
	cor.a = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.roughness = 1.0
	var pm := PlaneMesh.new()
	pm.size = Vector2(largura + 700, altura + 700)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(largura * 0.5, -1.0, altura * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static var _normais_agua: Array = []


## Material da água (shader com ondas, profundidade, refração e espuma) no tom do bioma.
static func material_agua(b: Dictionary) -> ShaderMaterial:
	if _normais_agua.is_empty():
		for k in 2:
			var ruido := FastNoiseLite.new()
			ruido.seed = 31 + k * 17
			ruido.frequency = 0.012 if k == 0 else 0.02
			ruido.fractal_octaves = 3
			var tex := NoiseTexture2D.new()
			tex.width = 256
			tex.height = 256
			tex.seamless = true
			tex.as_normal_map = true
			tex.bump_strength = 6.0
			tex.noise = ruido
			_normais_agua.append(tex)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/agua.gdshader")
	var base: Color = b["agua"]
	m.set_shader_parameter("cor_raso", Color(base.r * 1.05, base.g * 1.08, base.b, 1.0))
	m.set_shader_parameter("cor_fundo", Color(base.r * 0.2, base.g * 0.35, base.b * 0.5, 1.0))
	m.set_shader_parameter("gelo", 1.0 if b["neve"] else 0.0)
	m.set_shader_parameter("normal_a", _normais_agua[0])
	m.set_shader_parameter("normal_b", _normais_agua[1])
	return m


## Topo da coluna de terreno (em voxels, exclusivo) num sub-voxel.
func _topo_voxel(vx: int, vz: int) -> int:
	var c := Vector2i(vx >> 1, vz >> 1)
	if not dentro(c):
		return 0
	var i := _i(c)
	match terreno[i]:
		Terreno.AGUA:
			return nivel[i] * 3 - 3
		Terreno.ABISMO:
			return -10
		Terreno.PONTE:
			var sob: Array = sob_ponte.get(c, [Terreno.AGUA, 0])
			return -10 if sob[0] == Terreno.ABISMO else int(sob[1]) * 3 - 3
		Terreno.ROCHA:
			return nivel[i] * 3 + alt_rocha[i]
		Terreno.RAMPA:
			return roundi(_altura((vx + 0.5) * VOXEL, (vz + 0.5) * VOXEL) / VOXEL)
		Terreno.LAVA:
			return nivel[i] * 3 - 1
		_:
			return nivel[i] * 3


## Cratera do vulcão (topo da rocha vira lava acesa).
func eh_cratera(c: Vector2i) -> bool:
	return tipo == "vulcao" and Vector2(c.x - largura / 2 + 0.5, c.y - altura / 2 + 0.5).length() < 2.2


func _tv(vx: int, vz: int) -> int:
	return _topos[(vz + 1) * (largura * 2 + 2) + vx + 1]


func _malha_chunk(cx: int, cz: int) -> ArrayMesh:
	var v := VoxelBuilder.new(VOXEL)
	v.variacao = 0.05
	var verde_a := Color(bioma["grama_a"])
	var verde_b := Color(bioma["grama_b"])
	var terra := Color(bioma["terra"])
	var cor_estrada := Color(bioma["estrada"])
	var rocha := Color(bioma["rocha"])
	var rocha_b := Color(bioma["rocha_b"])
	var areia := Color(bioma["areia"])
	var madeira := Color("#7a5634")
	var madeira_b := Color("#5e4028")
	var neve := Color("#eef4f8")
	var rn := FastNoiseLite.new()
	rn.seed = semente + 5
	rn.frequency = 0.035
	for x in range(cx * CHUNK, mini((cx + 1) * CHUNK, largura)):
		for z in range(cz * CHUNK, mini((cz + 1) * CHUNK, altura)):
			var c := Vector2i(x, z)
			var i := _i(c)
			var t := terreno[i]
			var beira_agua := _vizinho_de(x, z, Terreno.AGUA)
			for sx in 2:
				for sz in 2:
					var vx := x * 2 + sx
					var vz := z * 2 + sz
					var topo := _tv(vx, vz)
					var fundo := mini(topo, mini(mini(_tv(vx + 1, vz), _tv(vx - 1, vz)),
						mini(_tv(vx, vz + 1), _tv(vx, vz - 1)))) - 1
					var n := rn.get_noise_2d(vx, vz) * 0.5 + 0.5
					var rnd := VoxelBuilder.aleatorio(Vector3i(vx, 3, vz), semente)
					# cor do topo
					var cor_topo: Color
					match t:
						Terreno.AGUA:
							cor_topo = areia.darkened(0.35).lerp(Color("#3a5a6a"), 0.5)
						Terreno.ABISMO, Terreno.PONTE:
							cor_topo = Color("#1a1614")
						Terreno.ROCHA:
							cor_topo = rocha.lerp(rocha_b, n)
							if tipo == "vulcao":
								if eh_cratera(c):
									cor_topo = Color("#ff7a1a").lerp(Color("#ffc23a"), n)
							elif bioma["neve"] or topo - nivel[i] * 3 >= 10:
								cor_topo = neve
						Terreno.LAVA:
							cor_topo = Color("#ff5a12").lerp(Color("#ffb02a"), n)
							if rnd > 0.78:
								cor_topo = Color("#4a2620")  # casca escura boiando
						_:
							cor_topo = verde_a.lerp(verde_b, n)
							if rnd > 0.93:
								cor_topo = cor_topo.lightened(0.12)
							if beira_agua and (tipo == "ilhas" or tipo == "canion" or rnd > 0.5):
								cor_topo = areia.lerp(cor_topo, 0.25 * n)
							cor_topo = cor_topo.lightened(0.05 * nivel[i]) if nivel[i] > 0 else cor_topo.darkened(0.03)
							if estrada[i] == 1 or t == Terreno.RAMPA:
								cor_topo = cor_estrada.lerp(cor_topo, 0.15 + 0.25 * rnd)
							elif caminhavel[i] == 0 and t == Terreno.GRAMA:
								cor_topo = cor_topo.lerp(rocha, 0.45)  # beira de penhasco
					for y in range(fundo, topo):
						var cor := cor_topo
						if y < topo - 1:
							var prof := topo - 1 - y
							if t == Terreno.ROCHA or t == Terreno.ABISMO or t == Terreno.PONTE:
								cor = rocha.lerp(rocha_b, float(y % 2)).darkened(0.03 * prof if y < 0 else 0.0)
							elif prof <= 1 and not bioma["neve"]:
								cor = terra
							else:
								# paredão em camadas (estratos)
								cor = rocha.lerp(rocha_b, 0.5 + 0.5 * sin(y * 1.7 + n * 2.0)).lerp(terra, 0.25 if tipo == "canion" else 0.0)
							if y < -4:
								cor = cor.darkened(clampf((-4 - y) * 0.12, 0.0, 0.7))
						var brilho := 0.0
						if y == topo - 1 and (t == Terreno.LAVA or (t == Terreno.ROCHA and eh_cratera(c))):
							brilho = 0.4 if cor.r < 0.5 else 1.8
						elif t == Terreno.ROCHA and tipo == "vulcao" and y < topo - 1 and rnd > 0.9 and (y + vx) % 4 == 0 \
								and Vector2(x - largura / 2 + 0.5, z - altura / 2 + 0.5).length() < 5.6:
							cor = Color("#ff6a1a")  # veios de lava no cone
							brilho = 1.2
						v.por(Vector3i(vx, y, vz), cor, brilho)
					# ponte: tábuas, corrimão e pilares
					if t == Terreno.PONTE:
						var yd := nivel[i] * 3 - 1
						var ao_longo_x := _ponte_ao_longo_x(c)
						var tabua := (vx if ao_longo_x else vz) % 2 == 0
						v.por(Vector3i(vx, yd, vz), madeira if tabua else madeira_b)
						# corrimão nas bordas que dão para água ou abismo
						var borda := false
						for d: Vector2i in [Vector2i(sx * 2 - 1, 0), Vector2i(0, sz * 2 - 1)]:
							var tv := tipo_terreno(c + d)
							if tv == Terreno.AGUA or tv == Terreno.ABISMO:
								borda = true
						if borda:
							v.por(Vector3i(vx, yd + 2, vz), madeira_b)
							if (vx + vz) % 3 == 0:
								v.por(Vector3i(vx, yd + 1, vz), madeira_b)
						if sx == 0 and sz == 0 and (x + z) % 3 == 0:
							for y in range(topo, yd):
								v.por(Vector3i(vx, y, vz), madeira_b.darkened(0.15))
	return v.construir(false)


func _ponte_ao_longo_x(c: Vector2i) -> bool:
	# a ponte corre na direção em que as vizinhas também são ponte
	var lx := 0
	var lz := 0
	for k in range(-3, 4):
		if tipo_terreno(c + Vector2i(k, 0)) == Terreno.PONTE:
			lx += 1
		if tipo_terreno(c + Vector2i(0, k)) == Terreno.PONTE:
			lz += 1
	return lx >= lz


func _vizinho_de(x: int, z: int, t: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if tipo_terreno(Vector2i(x, z) + d) == t:
			return true
	return false


func _malha_agua(cx: int, cz: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tem := false
	for x in range(cx * CHUNK, mini((cx + 1) * CHUNK, largura)):
		for z in range(cz * CHUNK, mini((cz + 1) * CHUNK, altura)):
			var c := Vector2i(x, z)
			var i := _i(c)
			var lv := -1
			if terreno[i] == Terreno.AGUA:
				lv = nivel[i]
			elif terreno[i] == Terreno.PONTE:
				var sob: Array = sob_ponte.get(c, [Terreno.ABISMO, 0])
				if sob[0] == Terreno.AGUA:
					lv = sob[1]
			if lv < 0:
				continue
			tem = true
			var y := lv * ALTURA_NIVEL - 0.3
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, y, z))
			st.add_vertex(Vector3(x + 1, y, z))
			st.add_vertex(Vector3(x + 1, y, z + 1))
			st.add_vertex(Vector3(x, y, z))
			st.add_vertex(Vector3(x + 1, y, z + 1))
			st.add_vertex(Vector3(x, y, z + 1))
	if not tem:
		return null
	return st.commit()


func _construir_enfeites(regiao := Rect2i()) -> void:
	# Um MultiMesh por pedaço do mapa e modelo: a câmera só desenha (e só
	# projeta sombra) dos pedaços que aparecem na tela.
	var grupos: Dictionary = {}  # [chunk_x, chunk_z, nome] -> Array
	for a in _arvores:
		var p: Vector3 = a[0]
		if regiao.has_area() and not regiao.has_point(Vector2i(int(p.x), int(p.z))):
			continue
		var k := [int(p.x) / CHUNK, int(p.z) / CHUNK, a[1]]
		if not grupos.has(k):
			grupos[k] = []
		grupos[k].append(a)
	for k: Array in grupos:
		var nome: String = k[2]
		_multimesh(ModelosRTS.malha(nome), grupos[k], not (nome.begins_with("flor") or nome.begins_with("capim")), Vector2i(k[0], k[1]))


func _multimesh(malha: Mesh, itens: Array, sombra: bool, chunk := Vector2i(-1, -1)) -> void:
	if itens.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malha
	mm.instance_count = itens.size()
	for i in itens.size():
		var it: Array = itens[i]
		var b := Basis(Vector3.UP, it[3]).scaled(Vector3.ONE * float(it[2]))
		mm.set_instance_transform(i, Transform3D(b, it[0]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.set_instance_shader_parameter("terreno", 1.0)
	if not sombra:
		# flores e capim: sem sombra e só de perto (são muitos e minúsculos)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 55.0
		mmi.visibility_range_end_margin = 8.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	else:
		mmi.visibility_range_end = 240.0
	if chunk.x >= 0:
		mmi.set_meta("chunk", chunk)
	add_child(mmi)


## Imagem do terreno para o minimapa (1 pixel por célula).
func imagem_minimapa() -> Image:
	var img := Image.create(largura, altura, false, Image.FORMAT_RGBA8)
	var grama := Color(bioma["grama_a"]).lerp(Color(bioma["grama_b"]), 0.5)
	for z in altura:
		for x in largura:
			var i := z * largura + x
			var cor: Color
			match terreno[i]:
				Terreno.AGUA: cor = Color("#c8dcea") if congelado else Color(bioma["agua"]).darkened(0.25)
				Terreno.ROCHA: cor = Color(bioma["rocha"]).lightened(0.15 if bioma["neve"] else 0.0)
				Terreno.ARVORE: cor = grama.darkened(0.45)
				Terreno.ABISMO: cor = Color("#141010")
				Terreno.PONTE: cor = Color("#8a6038")
				Terreno.RAMPA: cor = Color(bioma["estrada"])
				Terreno.LAVA: cor = Color("#ff6a1a")
				_:
					cor = grama.lightened(0.1 * nivel[i])
					if caminhavel[i] == 0:
						cor = cor.darkened(0.3)
					elif estrada[i] == 1:
						cor = cor.lerp(Color(bioma["estrada"]), 0.5)
			cor.a = 1.0
			img.set_pixel(x, z, cor)
	return img
