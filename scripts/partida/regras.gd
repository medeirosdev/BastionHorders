class_name Regras
extends RefCounted
## Regras de vitória das partidas entre jogadores (os modos de jogo). A
## Conquista (derrubar todos os prédios) vale sempre; cada regra acrescenta
## outro jeito de vencer ou de perder:
##   fortaleza  Cerco ao Castelo: quem perde todas as Fortalezas cai.
##   regicidio  Regicídio: cada um começa com o herói coroado; rei morto, reino caído.
##   colina     Rei da Colina: o primeiro time a somar 3 min sozinho na colina vence.
##   ouro       Corrida do Ouro: o primeiro time a coletar META_OURO vence.
##   blitz      Blitz: 15 min, começo rico e renda maior; vence quem tiver mais pontos.
##   caos       Guerra com Hordas: uma horda sem dono ataca os dois lados de tempos em tempos.
## Os modos contra a horda (Sobrevivência, Hordas Infinitas, Resistência,
## Caçada aos Chefes) ficam em Sobrevivencia.
##
## Tudo aqui roda na simulação (passo fixo, partida.rng): vale também online.

const PVP := {
	"conquista": {"nome": "Conquista", "curto": "Conquista",
		"desc": "Destrua todos os prédios do inimigo. O modo clássico."},
	"fortaleza": {"nome": "Cerco ao Castelo", "curto": "Cerco",
		"desc": "Derrube todas as Fortalezas inimigas: sem elas, o reino inteiro cai."},
	"regicidio": {"nome": "Regicídio", "curto": "Regicídio",
		"desc": "Cada lado começa com seu herói coroado, bem mais forte. Se o rei cair, o reino cai junto."},
	"colina": {"nome": "Rei da Colina", "curto": "Colina",
		"desc": "Segure a colina no centro do mapa com tropas só suas. Quem somar 3 minutos lá vence."},
	"ouro": {"nome": "Corrida do Ouro", "curto": "Corrida",
		"desc": "O primeiro time a coletar 20 000 de ouro vence. Saquear caravanas e segurar as minas decide."},
	"blitz": {"nome": "Blitz", "curto": "Blitz",
		"desc": "15 minutos, começo com ouro extra e renda +50%. No fim vence quem tiver mais pontos (abates e prédios derrubados)."},
	"caos": {"nome": "Guerra com Hordas", "curto": "Caos",
		"desc": "Partida normal, mas a cada 2 minutos uma horda sem dono sai do centro e ataca quem estiver mais perto."},
}
const ORDEM_PVP := ["conquista", "fortaleza", "regicidio", "colina", "ouro", "blitz", "caos"]

const PVE := {
	"ondas": {"nome": "Sobrevivência", "curto": "Ondas",
		"desc": "Ondas cada vez maiores vindas do norte, um chefe a cada 10. Quantas vocês aguentam?"},
	"infinito": {"nome": "Hordas Infinitas", "curto": "Infinito",
		"desc": "A horda nunca para de chegar. A cada 3:30 ela ganha um mutador novo; a cada 2:30, uma maré. Quanto tempo vocês duram?"},
	"resistencia": {"nome": "Resistência", "curto": "Resistência",
		"desc": "Aguente 20 ondas, mais duras que as da Sobrevivência, e a vitória é sua."},
	"chefes": {"nome": "Caçada aos Chefes", "curto": "Chefes",
		"desc": "Toda onda traz um chefe de uma facção. Derrote os oito para vencer."},
}
const ORDEM_PVE := ["ondas", "infinito", "resistencia", "chefes"]

const META_COLINA := 180.0
const RAIO_COLINA := 6.0
const META_OURO := 20000
const BLITZ_DURACAO := 900.0
const BLITZ_OURO := 700
const BLITZ_RENDA := 1.5

var partida: Partida
var regra := "conquista"
## Pontos por time: segundos na colina (colina) ou pontos de combate (blitz).
var pontos: Array[float] = [0.0, 0.0]
var colina := Vector3.INF
var dono_colina := -1          # time que está sozinho na colina agora (-1: ninguém / disputa)
var reis: Dictionary = {}      # idx do jogador -> Unidade
var morte_subita := false
var motivo := ""               # como a partida acabou (tela final)
var _t_seg := 0.0
var _avisos: Dictionary = {}
var _marco: Node3D
var _anel: MeshInstance3D
var _anel_dentro: MeshInstance3D
var _chama: MeshInstance3D
var _rotulo: Label3D


static func nome(r: String) -> String:
	return PVP.get(r, PVE.get(r, {})).get("nome", r)


func _init(p: Partida, r: String) -> void:
	partida = p
	regra = r if PVP.has(r) else "conquista"


## Depois das bases iniciais: ouro do Blitz, reis, colina.
func iniciar() -> void:
	match regra:
		"blitz":
			for j in partida.jogadores:
				j.ouro += BLITZ_OURO
				j.mult_ouro_base = BLITZ_RENDA
			partida.recalcular_reliquias()
		"regicidio":
			for j in partida.jogadores:
				_coroar(j)
		"colina":
			_montar_colina()
	for j in partida.jogadores:
		if j.humano and regra != "conquista":
			j.avisar("%s: %s" % [nome(regra), PVP[regra]["desc"]], Color("#ffd870"))


func _coroar(j: Jogador) -> void:
	var extras: Array = Dados.FACCOES[j.faccao].get("extras", [])
	if extras.size() < 5:
		return
	var f := j.fortaleza()
	if f == null:
		return
	var meio := Vector3(partida.mapa.largura * 0.5, 0, partida.mapa.altura * 0.5)
	var dir := (meio - f.global_position).normalized()
	var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(f.global_position + dir * 3.0), j.time, 8)
	var rei := partida.criar_unidade(extras[4], j, Mapa.centro_celula(c))
	j.pop += int(rei.info.get("pop", 0))
	rei.hp_max *= 2.5
	rei.hp = rei.hp_max
	rei.dano *= 1.3
	rei.set_meta("rei", true)
	rei.rig.scale *= 1.2
	var coroa := MeshInstance3D.new()
	coroa.mesh = ModelosRTS.malha("estrela")
	coroa.position = Vector3(0, 2.6, 0)
	coroa.scale = Vector3.ONE * 1.6
	rei.add_child(coroa)
	var tw := coroa.create_tween().set_loops()
	tw.tween_property(coroa, "rotation:y", TAU, 3.0).from(0.0)
	rei.parar()
	reis[j.idx] = rei


## O jogador perdeu por esta regra (além de ficar sem prédios)?
func perdeu(j: Jogador) -> bool:
	match regra:
		"fortaleza":
			for e: Estrutura in j.estruturas:
				if e.vivo and e.tipo == "fortaleza":
					return false
			return true
		"regicidio":
			var rei = reis.get(j.idx)
			return rei != null and (not is_instance_valid(rei) or not (rei as Unidade).vivo)
	return false


## Mensagem de eliminação conforme a regra.
func texto_eliminado(j: Jogador) -> String:
	match regra:
		"fortaleza": return "%s perdeu a última Fortaleza!" % j.nome
		"regicidio": return "O rei de %s caiu!" % j.nome
	return "%s foi eliminado!" % j.nome


## Morte de qualquer coisa (pontos do Blitz).
func ao_morrer(e: Entidade, atacante: Entidade) -> void:
	if regra != "blitz" or atacante == null or not is_instance_valid(atacante) or atacante.jogador == null:
		return
	var t := atacante.time
	if t < 0 or t > 1 or e.time == t or e.time < 0 or e.time > 1:
		return
	if e is Unidade:
		pontos[t] += 10.0 * maxf(1.0, float(e.info.get("pop", 1)))
	elif e is Estrutura:
		pontos[t] += maxf(20.0, float(e.info.get("custo", 60)) * 0.5)


func processar(dt: float) -> void:
	if partida.terminou:
		return
	_t_seg -= dt
	if _t_seg > 0.0:
		return
	_t_seg += 1.0
	match regra:
		"colina": _passo_colina()
		"ouro": _passo_ouro()
		"blitz": _passo_blitz()


# --- Rei da Colina -----------------------------------------------------------------------------

func _montar_colina() -> void:
	var meio := Vector2i(partida.mapa.largura / 2, partida.mapa.altura / 2)
	if partida.mapa.tipo == "vulcao":
		meio += Vector2i(0, roundi(partida.mapa.altura * 0.14))  # o meio é a cratera
	var c := _lugar_colina(meio)
	colina = Mapa.centro_celula(c)
	_marco = Node3D.new()
	_marco.name = "Colina"
	partida.mundo.add_child(_marco)
	_marco.position = Vector3(colina.x, Mapa.altura_em(colina), colina.z)
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosRTS.malha("marco_colina")
	_marco.add_child(mi)
	_anel = Efeitos.criar_anel(RAIO_COLINA * 2.0, Color(1, 1, 1), 0.55, 1)
	_marco.add_child(_anel)
	_anel_dentro = Efeitos.criar_anel(RAIO_COLINA * 1.2, Color(1, 1, 1), 0.18, 1)
	_anel_dentro.position.y = 0.05
	_marco.add_child(_anel_dentro)
	_chama = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 2.2)
	_chama.mesh = q
	_chama.material_override = FX.material(FX.tex_brilho(), true, 1)
	_chama.position = Vector3(0, 1.75, 0)
	_chama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marco.add_child(_chama)
	_rotulo = Label3D.new()
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.no_depth_test = true
	_rotulo.font_size = 44
	_rotulo.pixel_size = 0.009
	_rotulo.outline_size = 12
	_rotulo.position = Vector3(0, 3.4, 0)
	_marco.add_child(_rotulo)
	_pintar_colina()


## Célula perto de `meio` com chão livre em volta (o altar não fica em cima
## de mina, relíquia ou água).
func _lugar_colina(meio: Vector2i) -> Vector2i:
	var mapa := partida.mapa
	for r in 18:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var c := meio + Vector2i(dx, dz)
				var ok := true
				for oz in range(-3, 4):
					for ox in range(-3, 4):
						var k := c + Vector2i(ox, oz)
						if not mapa.dentro(k) or not mapa.terreno_livre(k) or mapa.ocupante.get(k) != null:
							ok = false
							break
					if not ok:
						break
				if ok:
					for rl: Reliquia in partida.reliquias:
						if Mapa.celula_de(rl.global_position).distance_to(c) < 5.0:
							ok = false
				if ok:
					return c
	return mapa.livre_mais_proxima(meio, 0, 14)


func _passo_colina() -> void:
	var presentes := {}
	for e: Entidade in partida._entidades_em(colina, RAIO_COLINA):
		if e is Unidade and e.vivo and (e as Unidade).guarnicao == null and not (e as Unidade).eh_coletor() \
				and e.time >= 0 and e.time <= 1 \
				and Vector2(e.global_position.x - colina.x, e.global_position.z - colina.z).length() <= RAIO_COLINA:
			presentes[e.time] = true
	var antes := dono_colina
	dono_colina = int(presentes.keys()[0]) if presentes.size() == 1 else -1
	if presentes.size() == 2 and antes >= 0:
		_avisar_times("A colina está em disputa!", Color("#ffb36a"), "disputa_%d" % int(partida.tempo / 20.0))
	if dono_colina >= 0:
		pontos[dono_colina] += 1.0
		if dono_colina != antes:
			for j in partida.jogadores:
				if j.time == dono_colina:
					j.avisar("Vocês tomaram a colina!", Color("#ffd870"), colina)
				else:
					j.avisar("O inimigo tomou a colina!", Color("#ff7a5a"), colina)
		var p := pontos[dono_colina]
		for marca in [60.0, 120.0, 150.0, 170.0]:
			if p == marca:
				var falta := int(META_COLINA - p)
				for j in partida.jogadores:
					j.avisar("%s na colina: faltam %d s para vencer!" % ["Vocês estão" if j.time == dono_colina else "O inimigo está", falta],
						Color("#ffd870") if j.time == dono_colina else Color("#ff7a5a"), colina)
		if p >= META_COLINA:
			motivo = "Segurou a colina por 3 minutos"
			_vencer(dono_colina)
	_pintar_colina()


func _pintar_colina() -> void:
	if _marco == null:
		return
	var cor := Color(0.95, 0.92, 0.85)
	if dono_colina >= 0:
		cor = _cor_time(dono_colina)
	_anel.set_instance_shader_parameter("cor", Color(cor.r, cor.g, cor.b, 0.75))
	_anel_dentro.set_instance_shader_parameter("cor", Color(cor.r, cor.g, cor.b, 0.22))
	_chama.material_override = FX.material_cor(FX.tex_brilho(), Color(cor.r, cor.g, cor.b, 0.85), 1)
	_rotulo.text = "Colina  %d · %d" % [int(pontos[0]), int(pontos[1])]
	_rotulo.modulate = cor.lightened(0.3)


func _cor_time(t: int) -> Color:
	for j in partida.jogadores:
		if j.time == t:
			return j.cor
	return Color.WHITE


# --- Corrida do Ouro / Blitz ----------------------------------------------------------------------

func ouro_do_time(t: int) -> int:
	var s := 0
	for j in partida.jogadores:
		if j.time == t:
			s += j.ouro_coletado
	return s


func _passo_ouro() -> void:
	for t in 2:
		var o := ouro_do_time(t)
		for marca in [10000, 15000, 18000]:
			if o >= marca:
				_avisar_todos("O time %s já coletou %d de %d de ouro!" % [["A", "B"][t], marca, META_OURO], _cor_time(t), "ouro_%d_%d" % [t, marca])
		if o >= META_OURO:
			motivo = "Coletou %d de ouro primeiro" % META_OURO
			_vencer(t)
			return


func _passo_blitz() -> void:
	var resta := BLITZ_DURACAO - partida.tempo
	for marca in [300.0, 120.0, 60.0, 10.0]:
		if resta <= marca and resta > marca - 1.5:
			_avisar_todos("Blitz: falta%s %s!" % ["m" if marca >= 120.0 else "", _tempo_txt(marca)], Color("#ffd870"), "blitz_%d" % int(marca))
	if resta > 0.0:
		return
	if pontos[0] == pontos[1]:
		if not morte_subita:
			morte_subita = true
			_avisar_todos("Empate! Morte súbita: o próximo ponto vence.", Color("#ff7a5a"), "subita")
		return
	var t := 0 if pontos[0] > pontos[1] else 1
	motivo = "%d a %d pontos no Blitz" % [int(pontos[t]), int(pontos[1 - t])]
	_vencer(t)


static func _tempo_txt(s: float) -> String:
	if s >= 60.0:
		var m := int(s) / 60
		return "%d minuto%s" % [m, "s" if m != 1 else ""]
	return "%d segundos" % int(s)


func _vencer(t: int) -> void:
	partida.encerrar(t)


func _avisar_todos(txt: String, cor: Color, chave: String) -> void:
	if _avisos.has(chave):
		return
	_avisos[chave] = true
	for j in partida.jogadores:
		j.avisar(txt, cor)


func _avisar_times(txt: String, cor: Color, chave: String) -> void:
	if _avisos.has(chave):
		return
	_avisos[chave] = true
	for j in partida.jogadores:
		j.avisar(txt, cor, colina)


# --- HUD -------------------------------------------------------------------------------------------

## Linha de placar no topo da tela (vazio: nada a mostrar).
func texto_hud(j: Jogador) -> String:
	var meu := j.time if j else 0
	var outro := 1 - meu
	match regra:
		"colina":
			var estado := "ninguém"
			if dono_colina == meu:
				estado = "SUA"
			elif dono_colina == outro:
				estado = "do inimigo"
			return "Rei da Colina · você %d s · inimigo %d s · meta %d s · colina: %s" % [int(pontos[meu]), int(pontos[outro]), int(META_COLINA), estado]
		"ouro":
			return "Corrida do Ouro · você %d · inimigo %d · meta %d" % [ouro_do_time(meu), ouro_do_time(outro), META_OURO]
		"blitz":
			var resta := maxf(0.0, BLITZ_DURACAO - partida.tempo)
			var rel := "MORTE SÚBITA" if morte_subita else "%d:%02d" % [int(resta) / 60, int(resta) % 60]
			return "Blitz · %s · pontos: você %d · inimigo %d" % [rel, int(pontos[meu]), int(pontos[outro])]
		"regicidio":
			var vivos := 0
			for k in reis:
				var r = reis[k]
				if is_instance_valid(r) and (r as Unidade).vivo and (r as Unidade).time == meu:
					vivos += 1
			return "Regicídio · proteja seu rei (%s) · derrube o rei inimigo" % ("vivo" if vivos > 0 else "caído")
		"fortaleza":
			var minhas := 0
			var deles := 0
			for e: Estrutura in partida.estruturas:
				if e.vivo and e.tipo == "fortaleza":
					if e.time == meu:
						minhas += 1
					elif e.time == outro:
						deles += 1
			return "Cerco ao Castelo · suas Fortalezas %d · inimigas %d" % [minhas, deles]
	return ""


## Ponto do mapa que a IA deve disputar (Vector3.INF: nenhum).
func ponto_ia() -> Vector3:
	return colina if regra == "colina" else Vector3.INF
