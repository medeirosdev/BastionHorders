class_name Partida
extends Control
## A partida: monta o mundo, a tela dividida (uma área por jogador humano),
## guarda todas as entidades e resolve dano, mortes, construção, treino e
## vitória.
##
## Configuração vem de Partida.config (preenchida pelo menu):
##   {"modo": "1v1"|"2v2"|"sobrevivencia", "regra": Regras.ORDEM_PVP|ORDEM_PVE, "semente": int,
##    "slots": [{"tipo": "humano"|"ia", "dispositivo": -1|0.., "faccao": "...", "dificuldade": 0..2}]}

const BALDE := 6.0
const CENA_MENU := "res://scenes/menu/menu.tscn"

static var config: Dictionary = {}
static var desligar: Array = []

var mundo: Node3D
var world3d: World3D
var mapa: Mapa
var nav: Navegacao
var nevoa: Nevoa  # null sem jogadores humanos (ou com --sem_nevoa)
var sol: DirectionalLight3D
var jogadores: Array[Jogador] = []
var unidades: Array = []
var estruturas: Array = []
var minas: Array = []
var areas: Array = []  # AreaJogador
var reliquias: Array = []  # Reliquia
## Sorteios que mexem no jogo (iguais nos dois computadores no multiplayer).
var rng := RandomNumberGenerator.new()
## Algum cano, extrator ou depósito mudou: refaz as redes de canos.
var rede_suja := false
var efeitos_ativos: Array = []  # habilidades/poderes que duram (Habilidades)
var projeteis: Array = []
## Simulação em passo fixo (_physics_process, 60/s). Em rede (lockstep) todo
## passo usa exatamente PASSO e só avança quando os comandos dos dois chegaram.
const PASSO := 1.0 / 60.0
var tick := 0
var rede: Rede = null
var _prox_nid := 1
var _por_nid: Dictionary = {}
var _proximo_passo: Array[Callable] = []
var ambiente: Ambiente
var pontes: Array = []          # Ponte (vãos destrutíveis)
var _ponte_da_celula: Dictionary = {}
var neutros: Jogador            # dono dos acampamentos (time 9, fora de `jogadores`)
var acampamentos: Array = []    # [{"centro": Vector3, "unidades": Array, "limpo": bool}]
var fauna: Fauna                # bichos selvagens (cervos, javalis, lobos)
var vulcao: Vulcao              # só na Caldeira de Brasa
var _explosoes: Array = []       # bombas de elixir prestes a explodir
var _t_reliquias := 0.0
var estatisticas: Estatisticas
var eventos: Eventos             # null com --sem_eventos
var sobrevivencia: Sobrevivencia # só nos modos contra a horda
var invasao: Sobrevivencia      # Guerra com Hordas: a horda sem dono numa partida entre jogadores
var regras: Regras              # regra de vitória das partidas entre jogadores
var tutorial: Tutorial          # só no modo tutorial guiado
var ias: Array = []
var tempo := 0.0
var pausado := false
var terminou := false
var dois_contra_dois := false
## "alta" (brilho e sombras longas), "media" (sombras) ou "baixa" (sem sombras, resolução 3D reduzida).
var qualidade := "media"

var _baldes: Dictionary = {}
var _t_checar := 0.0
var _menu_pausa: Control
var _fim: Control


static func camada_privada(idx: int) -> int:
	return 11 + idx


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_aplicar_argumentos()
	if config.is_empty():
		config = {"modo": "1v1", "semente": 0, "slots": [
			{"tipo": "humano", "dispositivo": -1, "faccao": "humanos"},
			{"tipo": "ia", "faccao": "goblins", "dificuldade": 1}]}
	dois_contra_dois = config.get("modo", "1v1") == "2v2"
	var modo_sobrevivencia: bool = config.get("modo", "1v1") == "sobrevivencia"
	var modo_tutorial: bool = config.get("modo", "1v1") == "tutorial"
	var regra: String = config.get("regra", "ondas" if modo_sobrevivencia else "conquista")
	var semente: int = config.get("semente", 0)
	if modo_tutorial and semente == 0:
		semente = Tutorial.SEMENTE_TUTORIAL
	if semente == 0:
		semente = randi() % 999999 + 1
	world3d = World3D.new()
	rng.seed = semente
	add_child(Icones.new())
	qualidade = config.get("qualidade", "media")
	if qualidade == "alta" and config["slots"].filter(func(x: Dictionary) -> bool: return x.get("tipo", "") == "humano").size() >= 3:
		qualidade = "media"  # 3-4 telas: alivia a GPU

	# jogadores (2v2: 0 e 2 no time 0; 1 e 3 no time 1)
	var slots: Array = config["slots"]
	for i in slots.size():
		var s: Dictionary = slots[i]
		var j := Jogador.new(i, i % 2, s.get("faccao", "humanos"))
		j.humano = s.get("tipo", "ia") == "humano"
		j.dispositivo = s.get("dispositivo", -2) if j.humano else -2
		j.dificuldade = s.get("dificuldade", 1)
		if modo_sobrevivencia:
			j.time = 0
		if s.has("perfil"):
			j.personalizar(s["perfil"])
		jogadores.append(j)
	_ajustar_cores()
	if modo_sobrevivencia:
		sobrevivencia = Sobrevivencia.new(self, regra if Regras.PVE.has(regra) else "ondas")
	elif not modo_tutorial:
		regras = Regras.new(self, regra)
		if regras.regra == "caos":
			invasao = Sobrevivencia.new(self, "caos")

	var cfg_rede: Dictionary = config.get("rede", {})
	if not cfg_rede.is_empty() and Rede.ativa():
		rede = Rede.new()
		add_child(rede)
		rede.configurar(self, int(cfg_rede.get("local", 0)))
		Engine.time_scale = 1.0
	_montar_telas()
	_montar_mundo(semente)
	for j in jogadores:
		_base_inicial(j)
	if regras:
		regras.iniciar()
	if not OS.get_cmdline_user_args().has("--sem_neutros") and sobrevivencia == null and not modo_tutorial:
		_criar_acampamentos()
		if not OS.get_cmdline_user_args().has("--sem_fauna"):
			fauna = Fauna.new(self)
	estatisticas = Estatisticas.new(self)
	if not OS.get_cmdline_user_args().has("--sem_eventos") and not modo_tutorial:
		eventos = Eventos.new(self)
	if mapa.tipo == "vulcao":
		vulcao = Vulcao.new(self)
	for j in jogadores:
		var com_ia := not j.humano and not modo_tutorial
		if rede:
			# em rede cada máquina só controla o próprio jogador (--rede_ia: a IA joga por ele, para testes)
			com_ia = j.idx == rede.local_idx and bool(cfg_rede.get("ia", false))
		if com_ia and not OS.get_cmdline_user_args().has("--sem_ia"):
			var ia := IA.new()
			ia.configurar(self, j)
			add_child(ia)
			ias.append(ia)
	if config.get("nevoa", true) and not OS.get_cmdline_user_args().has("--sem_nevoa"):
		nevoa = Nevoa.new(self)
		if not nevoa.ativa():
			nevoa = null
	for a: AreaJogador in areas:
		a.iniciar()
	if modo_tutorial:
		tutorial = Tutorial.new(self)
	_teste_hud()
	Som.musica(true)


## Teste: --construir=tipo (já entra no modo de construção), --giro=rad,
## --selecionar (seleciona o exército), --zoom=n e --foco=x,z na primeira tela.
func _teste_hud() -> void:
	var a: AreaJogador = areas[0]
	if a.jogador == null:
		return
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=")
		match kv[0]:
			"construir":
				a.cursor_fixo = true
				a.cursor = a.size * Vector2(0.42, 0.42)
				a._iniciar_construcao(kv[1])
			"giro":
				a.giro = float(kv[1])
			"zoom":
				a.zoom = float(kv[1])
			"foco":  # --foco=x,z (célula)
				var xz := kv[1].split(",")
				a.foco = Mapa.centro_celula(Vector2i(int(xz[0]), int(xz[1])))
			"selecionar":
				a._selecionar_exercito(false)
			"pausar":
				get_tree().create_timer(1.5, true).timeout.connect(alternar_pausa)
			"tut_passo":
				if tutorial:
					var alvo_p := int(kv[1])
					while tutorial.passo < alvo_p and not tutorial.concluido:
						tutorial.pular_passo()
			"cenario":
				_cenario(a, kv[1])


## Teste: monta na frente da base do jogador 1 as coisas novas, prontas, e
## põe a câmera nelas. "defesa" ou "economia".
func _cenario(a: AreaJogador, qual: String) -> void:
	var j := a.jogador
	var f := j.fortaleza()
	j.ouro += 5000
	var meio := Vector3(mapa.largura * 0.5, 0, mapa.altura * 0.5)
	var d := (meio - f.global_position).normalized()
	var lado := Vector3(-d.z, 0, d.x)
	var base := f.global_position + d * 7.0
	var predios := ["quartel", "ferraria", "oficina", "santuario", "deposito"]
	for i in predios.size():
		var c := Mapa.celula_de(f.global_position - d * 6.5 + lado * (float(i) - 2.0) * 3.4) - Vector2i.ONE
		if motivo_nao_construir(j, predios[i], c) == "":
			criar_estrutura(predios[i], j, c, true)
	if qual == "torres":
		# linha das torres comuns da facção atirando numa leva de inimigos que vem andando
		var lista := ["torre_flechas", "torre_balista", "torre_geada", "torre_chamas", "torre_canhao", "torre_raios", "torre_morteiro"]
		var frente := f.global_position + d * 10.0
		var feitas := 0
		for k in lista.size():
			for tenta in 4:
				var ct := Mapa.celula_de(frente + lado * (float(k) - 3.0) * 2.6 + d * float(tenta)) - Vector2i.ONE
				if motivo_nao_construir(j, lista[k], ct) == "":
					criar_estrutura(lista[k], j, ct, true)
					feitas += 1
					break
		var inimigo: Jogador = null
		for o in jogadores:
			if o.time != j.time:
				inimigo = o
		if inimigo:
			var ui: Array = Dados.FACCOES[inimigo.faccao]["unidades"]
			var nids: Array = []
			for k in 21:
				var longe := 13.0 if not "--parados" in OS.get_cmdline_user_args() else 6.0
				var u := criar_unidade(ui[1 + k % 3], inimigo, frente + d * (longe + float(k / 7) * 1.6) + lado * (float(k % 7) - 3.0) * 2.2)
				u.hp_max *= 10.0
				u.hp = u.hp_max
				nids.append(u.nid)
			if not "--parados" in OS.get_cmdline_user_args():
				cmd(inimigo, ["ir", nids, f.global_position, false])
		a.foco = frente + d * 3.0
		a.zoom = 20.0 if not "--parados" in OS.get_cmdline_user_args() else 13.0
		print("cenário torres: %d torres de %s" % [feitas, j.faccao])
		return
	if qual == "canos":
		# cano por cima de uma paliçada sua, de uma árvore e de um rio
		var c0 := Mapa.celula_de(base)
		var cp := c0
		var ca := c0 + Vector2i(1, 0)
		var cw := c0 + Vector2i(2, 0)
		var iw := cw.y * mapa.largura + cw.x
		var ia := ca.y * mapa.largura + ca.x
		mapa.alterar_terreno([[ca, Mapa.Terreno.ARVORE, mapa.nivel[ia], false], [cw, Mapa.Terreno.AGUA, mapa.nivel[iw], false]])
		print("cenário canos: paliçada '%s'" % construir(j, "palicada", cp))
		var n := construir_linha(j, "cano", cp, cw)
		print("cenário canos: %d canos de 3; paliçada ainda lá: %s; árvore: %s" % [n, mapa.ocupante.get(cp) is Estrutura and (mapa.ocupante[cp] as Estrutura).tipo == "palicada",
			mapa.tipo_terreno(ca) == Mapa.Terreno.ARVORE])
		a.foco = Mapa.centro_celula(ca)
		a.zoom = 10.0
		return
	if qual == "elixir":
		# tropas de vários tipos (cards), bombas de elixir e uma explosão em cadeia
		j.elixir = 400.0
		var us: Array = Dados.FACCOES[j.faccao]["unidades"]
		for k in 14:
			criar_unidade(us[1 + k % 4], j, base + lado * (float(k % 7) - 3.0) * 1.1 + d * float(k / 7) * 1.2)
		for k in 3:
			criar_unidade(us[0], j, f.global_position + d * 3.0 + lado * float(k))
		var bombas: Array = []
		for k in 3:
			var cb := Mapa.celula_de(base + d * 8.0 + lado * (float(k) - 1.0) * 2.6) - Vector2i.ONE
			if motivo_nao_construir(j, "bomba_elixir", cb) == "":
				bombas.append(criar_estrutura("bomba_elixir", j, cb, true))
		cmd(j, ["elixir", us[1]])
		cmd(j, ["elixir", us[1]])
		a.foco = base + d * 4.0
		a.zoom = 20.0
		print("cenário elixir: %d bombas, elixir %d, %s com %d estrelas" % [bombas.size(), int(j.elixir), us[1], j.nivel_elixir(us[1])])
		if "--demolir" in OS.get_cmdline_user_args() and bombas.size() >= 2:
			var antes := j.ouro
			var erro_f := cmd(j, ["demolir", [f.nid]])
			cmd(j, ["demolir", [(bombas[1] as Estrutura).nid]])
			print("cenário elixir: demolir fortaleza única -> '%s'; bomba demolida devolveu %d de ouro (custo %d)" % [erro_f, j.ouro - antes, int(Dados.ESTRUTURAS["bomba_elixir"]["custo"])])
			a._selecionar([bombas[0]], false)
		if "--explodir" in OS.get_cmdline_user_args() and not bombas.is_empty():
			var ref_b: WeakRef = weakref(bombas[0])
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				var b0: Estrutura = ref_b.get_ref()
				if b0 != null and b0.vivo:
					b0.receber_dano(99999.0, "cerco", null)
				get_tree().create_timer(2.0).timeout.connect(func() -> void:
					print("cenário elixir: bombas vivas depois da explosão: %d" % j.estruturas.filter(func(e: Estrutura) -> bool: return e.vivo and e.tipo == "bomba_elixir").size())))
		return
	if qual == "bichos" and neutros:
		var ponto := f.global_position + d * 6.0
		var tipos_b := ["cervo", "cervo", "javali", "lobo_cinza", "lobo_cinza"]
		for k in tipos_b.size():
			var u := criar_unidade(tipos_b[k], neutros, ponto + lado * (k - 2) * 1.6)
			u.rotation.y = PI * 0.25 * k
		a.foco = ponto
		a.zoom = 12.0
		return
	if qual == "fauna" and fauna:
		# coletor sozinho perto de uma matilha e soldados caçando um cervo
		var lobos: Dictionary = {}
		var cervos: Dictionary = {}
		for b: Dictionary in fauna.bandos:
			var bp: Vector3 = b["casa"]
			if b["tipo"] == "lobo_cinza" and (lobos.is_empty() or bp.distance_to(f.global_position) < (lobos["casa"] as Vector3).distance_to(f.global_position)):
				lobos = b
			if b["tipo"] == "cervo" and (cervos.is_empty() or bp.distance_to(f.global_position) < (cervos["casa"] as Vector3).distance_to(f.global_position)):
				cervos = b
		var lp: Vector3 = lobos["casa"]
		var coletor := criar_unidade(Dados.FACCOES[j.faccao]["unidades"][0], j, lp + Vector3(5, 0, 0))
		coletor.mandar_mover(lp + Vector3(7, 0, 2))
		var cp: Vector3 = cervos["casa"]
		var cacadores: Array = []
		for k in 3:
			cacadores.append(criar_unidade(Dados.FACCOES[j.faccao]["unidades"][2], j, cp + Vector3(-6, 0, k)))
		var presa: Unidade = cervos["membros"][0]
		cmd(j, ["atacar", nids(cacadores), presa.nid])
		a.foco = lp
		print("cenário fauna: coletor perto dos lobos em ", lp, ", caçadores no cervo em ", cp)
		var ref_c: WeakRef = weakref(coletor)
		var ref_p: WeakRef = weakref(presa)
		get_tree().create_timer(14.0).timeout.connect(func() -> void:
			var c1: Unidade = ref_c.get_ref()
			var c2: Unidade = ref_p.get_ref()
			print("cenário fauna: coletor %s; cervo %s; ouro %d" % ["vivo" if c1 != null and c1.vivo else "morto",
				"vivo" if c2 != null and c2.vivo else "caçado", j.ouro]))
		return
	if qual == "ajustes":
		# 1) cano subindo a montanha mais perto da fortaleza
		var fc := f.celula + f.tam / 2
		var rocha := Vector2i(-1, -1)
		var melhor := INF
		for x in range(fc.x - 26, fc.x + 27):
			for z in range(fc.y - 26, fc.y + 27):
				var cc := Vector2i(x, z)
				if mapa.dentro(cc) and mapa.tipo_terreno(cc) == Mapa.Terreno.ROCHA and Mapa.topo_celula(cc) >= 3.0 and Vector2(cc - fc).length() < melhor:
					melhor = Vector2(cc - fc).length()
					rocha = cc
		if rocha.x >= 0:
			var dir := Vector2(rocha - fc).normalized()
			var ini := fc + Vector2i((dir * 3.5).round())
			var fim := rocha + Vector2i((dir * 3.0).round()) + Vector2i(0, 2)
			var n := 0
			for cc in linha_celulas(ini, fim):
				var mot := motivo_nao_construir(j, "cano", cc)
				if mot == "":
					criar_estrutura("cano", j, cc, true)
					n += 1
				else:
					print("  cano em ", cc, ": ", mot, " (", mapa.tipo_terreno(cc), ")")
			print("cenário ajustes: %d canos de %s até %s (rocha em %s, altura %.1f)" % [n, str(ini), str(fim), str(rocha), Mapa.topo_celula(rocha)])
			a.foco = Mapa.centro_celula(rocha)
		# 2) lenhadores na árvore mais perto
		var arv := Vector2i(-1, -1)
		melhor = INF
		for x in range(fc.x - 20, fc.x + 21):
			for z in range(fc.y - 20, fc.y + 21):
				var cc := Vector2i(x, z)
				if mapa.tipo_terreno(cc) == Mapa.Terreno.ARVORE and Vector2(cc - fc).length() < melhor:
					melhor = Vector2(cc - fc).length()
					arv = cc
		var lenhadores: Array = []
		for k in 4:
			lenhadores.append(criar_unidade(Dados.FACCOES[j.faccao]["unidades"][1], j, f.global_position + d * 3.0 + lado * k))
		cmd(j, ["derrubar", nids(lenhadores), arv])
		print("cenário ajustes: derrubando a árvore em ", arv)
		if OS.get_cmdline_user_args().has("--foco_arvore"):
			a.foco = Mapa.centro_celula(arv)
			a.zoom = 13.0
		get_tree().create_timer(18.0).timeout.connect(func() -> void:
			var restam := 0
			for x in range(arv.x - 3, arv.x + 4):
				for z in range(arv.y - 3, arv.y + 4):
					if mapa.tipo_terreno(Vector2i(x, z)) == Mapa.Terreno.ARVORE:
						restam += 1
			print("cenário ajustes: aos 18 s a árvore alvo é %s; restam %d árvores em volta" % [
				"chão" if mapa.tipo_terreno(arv) != Mapa.Terreno.ARVORE else "árvore", restam]))
		# 3) caminho atravessando a fortaleza
		var de := f.global_position - lado * 3.0
		var para := f.global_position + lado * 3.0
		var cam := nav.caminho(j.time, de, para)
		print("cenário ajustes: caminho através da fortaleza com %d pontos (reto seria ~6)" % cam.size())
		return
	if qual == "barcos":
		# doca na margem mais perto, barco e uma tropa que embarca e desembarca do outro lado
		var cm := mapa.margem_para_barco(Mapa.celula_de(f.global_position), 60)
		if cm.x < 0:
			print("cenário barcos: sem água")
			return
		for dz in range(-3, 3):
			for dx in range(-3, 3):
				var cd := cm + Vector2i(dx, dz)
				if mapa.area_livre(cd, Vector2i(2, 2)) and mapa.agua_vizinha(cd, Vector2i(2, 2)):
					criar_estrutura("doca", j, cd, true)
					break
			if j.contar("doca") > 0:
				break
		var b := criar_unidade("barco", j, Mapa.centro_celula(cm))
		print("cenário barcos: margem %s terreno %d navegavel %s, barco em %s" % [str(cm), mapa.tipo_terreno(cm), str(mapa.navegavel(cm)), str(b.global_position)])
		get_tree().create_timer(30.0).timeout.connect(func() -> void: a.foco = b.global_position)
		get_tree().create_timer(44.0).timeout.connect(func() -> void:
			a.foco = b.global_position
			print("cenário barcos: a bordo %d" % b.carga_barco.size()))
		get_tree().create_timer(20.0).timeout.connect(func() -> void:
			print("cenário barcos: barco agora em %s (célula %s, navegável %s)" % [str(b.global_position), str(Mapa.celula_de(b.global_position)), str(mapa.navegavel(Mapa.celula_de(b.global_position)))]))
		var tropa: Array = []
		for k in 6:
			var ct := mapa.livre_mais_proxima(cm, j.time, 6)
			tropa.append(criar_unidade(Dados.FACCOES[j.faccao]["unidades"][1 + k % 2], j, Mapa.centro_celula(ct) + Vector3(k % 3 - 1, 0, k / 3) * 0.6))
		cmd(j, ["embarcar", nids(tropa), b.nid])
		a.foco = Mapa.centro_celula(cm)
		a.zoom = 26.0
		var alvo_d := Vector3(cm.x + 3.5, 0, mapa.altura - cm.y - 0.5)
		print("cenário barcos: caminho de água até o outro lado: %d pontos" % nav.caminho_agua(b.global_position, alvo_d).size())
		get_tree().create_timer(10.0).timeout.connect(func() -> void:
			print("cenário barcos: a bordo %d, indo desembarcar em %s" % [b.carga_barco.size(), str(alvo_d)])
			cmd(j, ["desembarcar", [b.nid], alvo_d, false, true]))
		return
	if qual == "unidades":
		# todas as unidades extras e heróis de cada facção, em fileiras, para ver os modelos
		var fileira := 0
		for fac in Dados.ORDEM_FACCOES:
			var lista: Array = Dados.FACCOES[fac].get("extras", [])
			for k in lista.size():
				var pos := base + lado * (float(k) - 2.0) * 1.6 + d * (float(fileira) * 1.8 - 3.0)
				var u := criar_unidade(lista[k], j, pos)
				u.casa = u.global_position
				if k == 4:
					for _n in 15:
						u.ganhar_abate()
				elif k < 2:
					for _n in 8:
						u.ganhar_abate()
			fileira += 1
		a.foco = base + d * 0.6
		return
	if qual == "defesa":
		# fosso com ponte levadiça, muralha com caldeirão, torre melhorada e armadilhas
		for i in range(-4, 5):
			var c := Mapa.celula_de(base + lado * i)
			if motivo_nao_construir(j, "fosso", c) == "":
				criar_estrutura("fosso", j, c, true)
		await get_tree().process_frame
		await get_tree().process_frame
		var cp := Mapa.celula_de(base)
		if mapa.cabe_ponte(cp):
			criar_estrutura("ponte_levadica", j, cp, true)
		for i in range(-4, 5):
			if i == 0:
				continue
			var c := Mapa.celula_de(base - d * 1.0 + lado * i)
			if not mapa.area_livre(c, Vector2i.ONE, false):
				continue
			var w := criar_estrutura("muralha_reforcada" if absi(i) < 3 else "muralha", j, c, true)
			if absi(i) == 1:
				w.instalar_caldeirao()
		var ct := Mapa.celula_de(base - d * 3.0 + lado * 4.0) - Vector2i.ONE
		if motivo_nao_construir(j, "torre_flechas", ct) == "":
			criar_estrutura("torre_flechas", j, ct, true).aplicar_ramo(0)
		for i in 3:
			var c := Mapa.celula_de(base + d * 2.5 + lado * (i - 1) * 1.5)
			if mapa.area_livre(c, Vector2i.ONE, false):
				criar_estrutura("fosso_estacas" if i != 1 else "mina_terrestre", j, c, true)
		a.foco = base
	elif qual == "economia":
		var m := mina_mais_proxima(f.global_position, 18.0)
		var melhor := Vector2i(-1, -1)
		var md := INF
		for x in range(m.celula.x - 3, m.celula.x + 4):
			for z in range(m.celula.y - 3, m.celula.y + 4):
				var c := Vector2i(x, z)
				if motivo_nao_construir(j, "extrator", c) == "":
					var dd := Vector3(c.x + 1, 0, c.y + 1).distance_to(f.global_position)
					if dd < md:
						md = dd
						melhor = c
		if melhor.x >= 0:
			criar_estrutura("extrator", j, melhor, true)
			var ce := Vector2(melhor) + Vector2.ONE
			var cf := Vector2(f.celula) + Vector2(f.tam) * 0.5
			var pa := Vector2i(clampi(roundi(cf.x - 0.5), melhor.x - 1, melhor.x + 2), clampi(roundi(cf.y - 0.5), melhor.y - 1, melhor.y + 2))
			if pa.x >= melhor.x and pa.x <= melhor.x + 1 and pa.y >= melhor.y and pa.y <= melhor.y + 1:
				pa.y = melhor.y + 2 if cf.y > ce.y else melhor.y - 1
			var pb := Vector2i(clampi(roundi(ce.x - 0.5), f.celula.x - 1, f.celula.x + f.tam.x), clampi(roundi(ce.y - 0.5), f.celula.y - 1, f.celula.y + f.tam.y))
			for c in linha_celulas(pa, pb):
				if mapa.area_livre(c, Vector2i.ONE, false):
					criar_estrutura("cano", j, c, true)
			a.foco = Vector3(ce.x, 0, ce.y).lerp(Vector3(cf.x, 0, cf.y), 0.5)
		for i in 2:
			var c := Mapa.celula_de(base + lado * (i * 4.0 - 2.0) + d * 2.0) - Vector2i.ONE
			if motivo_nao_construir(j, "casa", c) == "":
				criar_estrutura("casa", j, c, true)
		criar_unidade("caravana", j, base)


## Argumentos de teste: --auto (só IAs), --faccoes=a,b,c,d, --semente=N, --2v2,
## --captura=x.png (salva a tela depois de --tempo=s segundos e sai).
var _captura := ""
var _t_captura := 0.0
var _velocidade := 1.0
var _log := false


func _registrar() -> void:
	var linha := "[%4ds]" % int(tempo)
	for j in jogadores:
		var torres := 0
		var muros := 0
		var extras := {}
		for e: Estrutura in j.estruturas:
			if e.info["categoria"] == "torre": torres += 1
			elif e.info["categoria"] == "barreira": muros += 1
			if e.ramo != "": extras["ramo"] = extras.get("ramo", 0) + 1
			if e.caldeirao: extras["oleo"] = extras.get("oleo", 0) + 1
			if e.info.has("gatilho"): extras["armad"] = extras.get("armad", 0) + 1
			if e.tipo == "muralha_reforcada": extras["refor"] = extras.get("refor", 0) + 1
			if e.info.get("extrator", false): extras["ext"] = "%d/%d" % [int(str(extras.get("ext", "0/0")).split("/")[0]) + int(e.conectado), int(str(extras.get("ext", "0/0")).split("/")[1]) + 1]
			if e.info.get("cano", false): extras["canos"] = extras.get("canos", 0) + 1
			if e.info.get("casa", false): extras["civis"] = extras.get("civis", 0) + e.moradores().size()
		var ext_fac: Array = Dados.FACCOES[j.faccao].get("extras", [])
		for u: Unidade in j.unidades:
			if u.info.get("caravana", false): extras["carav"] = extras.get("carav", 0) + 1
			if u.tipo in ext_fac and not u.heroi: extras["xtra"] = extras.get("xtra", 0) + 1
			if u.voa: extras["voa"] = extras.get("voa", 0) + 1
			if u.estrelas > 0: extras["vet"] = extras.get("vet", 0) + 1
			if u.heroi: extras["heroi"] = "nv%d" % u.nivel()
			if u.formacao > 0: extras["form"] = extras.get("form", 0) + 1
		if j.t_poder > 0.0 and tempo > 95.0: extras["poder"] = int(j.t_poder)
		linha += " | %s %s: ouro %d pop %d/%d est %d (torres %d muros %d) un %d abates %d %s" % [j.nome, j.faccao.substr(0, 4), j.ouro, j.pop, j.pop_max, j.estruturas.size(), torres, muros, j.unidades.size(), j.abates, str(extras) if not extras.is_empty() else ""]
	print(linha)
	print("   relíquias: ", ", ".join(reliquias.map(func(r: Reliquia) -> String: return "%s=%d" % [r.tipo, r.dono])), "  efeitos ativos ", efeitos_ativos.size())
	var barcos := unidades.filter(func(u: Unidade) -> bool: return u.barco)
	var a_bordo := 0
	for b: Unidade in barcos:
		a_bordo += b.carga_barco.size()
	print("   %s · %s%s · barcos %d (a bordo %d) · praga %d · mercador %s · minas %d%s" % [ambiente.nome_estacao(), ambiente.clima,
		" · GELO" if mapa.congelado else "", barcos.size(), a_bordo, int(eventos.praga) if eventos else 0,
		"sim" if eventos and eventos.mercador else "não", minas.size(), _texto_modo_log()])
	var vp := (areas[0] as AreaJogador).viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	print("   render cpu %.1fms gpu %.1fms | script partida %.1fms unidades %.1fms" % [RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp), _prof_partida / 1000.0, Unidade.prof / 1000.0])
	print("   fps %d  entidades %d  process %.1fms  draw calls %d  primitivas %dk  objetos %d" % [Engine.get_frames_per_second(), unidades.size() + estruturas.size(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])


func _texto_modo_log() -> String:
	var t := ""
	for h in [sobrevivencia, invasao]:
		if h:
			t += " · " + (h as Sobrevivencia).texto_hud()
	if regras and regras.regra != "conquista":
		t += " · " + regras.texto_hud(jogadores[0])
	return t


func _aplicar_argumentos() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.is_empty():
		return
	var n := 4 if args.has("2v2") else 2
	var fac: Array = args.get("faccoes", "humanos,goblins,magicos,corrompidos").split(",")
	if args.has("tutorial"):
		config = {
			"modo": "tutorial",
			"semente": int(args.get("semente", str(Tutorial.SEMENTE_TUTORIAL))),
			"mapa": "vale",
			"tamanho": "normal",
			"qualidade": args.get("qualidade", "media"),
			"slots": [
				{"tipo": "humano", "dispositivo": -1, "faccao": "humanos"},
				{"tipo": "ia", "faccao": "goblins", "dificuldade": 0},
			],
		}
	elif args.has("auto") or args.has("humanos"):
		var humanos := int(args.get("humanos", "0"))
		var slots: Array = []
		for i in n:
			if i < humanos:
				slots.append({"tipo": "humano", "dispositivo": -1 if i == 0 else i - 1, "faccao": fac[i % fac.size()]})
			else:
				slots.append({"tipo": "ia", "faccao": fac[i % fac.size()], "dificuldade": 2})
		var modo := "2v2" if n == 4 else "1v1"
		if args.has("sobrevivencia"):
			modo = "sobrevivencia"
			if args.has("solo"):
				slots = slots.slice(0, 1)
		config = {"modo": modo, "semente": int(args.get("semente", "7")), "slots": slots,
			"mapa": args.get("mapa", "vale"), "tamanho": args.get("tamanho", "grande"), "qualidade": args.get("qualidade", "media")}
		if args.has("regra"):
			config["regra"] = args["regra"]
	_captura = args.get("captura", "")
	_t_captura = float(args.get("tempo", "5"))
	_velocidade = float(args.get("velocidade", "1"))
	_log = args.has("log")
	desligar = args.get("desligar", "").split(",")
	Engine.time_scale = _velocidade


# --- Montagem -------------------------------------------------------------------------

func _montar_telas() -> void:
	var humanos: Array[Jogador] = []
	for j in jogadores:
		if j.humano and (rede == null or (j.idx == rede.local_idx and not bool(config.get("rede", {}).get("ia", false)))):
			humanos.append(j)
	var n := maxi(1, humanos.size())
	for i in n:
		var a := AreaJogador.new()
		a.partida = self
		a.jogador = humanos[i] if i < humanos.size() else null
		add_child(a)
		areas.append(a)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	var tam := get_viewport_rect().size
	var n := areas.size()
	for i in n:
		var r := Rect2(Vector2.ZERO, tam)
		if n == 2:
			r = Rect2(Vector2(tam.x * 0.5 * i, 0), Vector2(tam.x * 0.5, tam.y))
		elif n >= 3:
			r = Rect2(Vector2(tam.x * 0.5 * (i % 2), tam.y * 0.5 * (i / 2)), tam * 0.5)
		(areas[i] as AreaJogador).definir_retangulo(r)


func _montar_mundo(semente: int) -> void:
	mundo = Node3D.new()
	mundo.name = "Mundo"
	(areas[0] as AreaJogador).viewport.add_child(mundo)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#2a3a44")
	# neblina de profundidade: com a câmera inclinada, o horizonte some suave
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("#8a9aa8")
	e.fog_depth_begin = 70.0
	e.fog_depth_end = 260.0
	e.fog_density = 0.6
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#a8b4c8")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.glow_enabled = qualidade != "baixa" and not desligar.has("glow")
	e.glow_intensity = 0.45 if qualidade == "alta" else 0.32
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 1.35  # só o que brilha de verdade (lava, tochas, magia)
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.08
	e.adjustment_contrast = 1.06
	if desligar.has("ajuste"):
		e.adjustment_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	mundo.add_child(env)

	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-47, -34, 0)
	sol.light_energy = 1.25
	sol.light_color = Color("#fff4e0")
	sol.shadow_enabled = not desligar.has("sombra")
	sol.directional_shadow_max_distance = 60.0
	sol.directional_shadow_fade_start = 0.8
	sol.shadow_opacity = 0.85
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if qualidade == "alta" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if qualidade == "alta":
		e.ssao_enabled = true
		e.ssao_radius = 1.2
		e.ssao_intensity = 1.6
	sol.shadow_blur = 0.6
	mundo.add_child(sol)
	ambiente = Ambiente.new()
	ambiente.name = "Ambiente"
	add_child(ambiente)

	mapa = Mapa.new()
	mapa.name = "Mapa"
	var tipo_mapa: String = config.get("mapa", "vale")
	if tipo_mapa == "aleatorio" or not Mapa.TIPOS.has(tipo_mapa):
		tipo_mapa = Mapa.ORDEM_TIPOS[absi(semente) % Mapa.ORDEM_TIPOS.size()]
	var t0 := Time.get_ticks_msec()
	mapa.gerar(semente, jogadores.size(), dois_contra_dois or sobrevivencia != null, tipo_mapa, config.get("tamanho", "grande"))
	if config.get("modo", "") == "tutorial":
		Tutorial.preparar_mapa(mapa)
	if sobrevivencia:
		# os dois defensores ficam no sul; a horda vem das clareiras do norte
		var b1 := mapa.bases[1]
		mapa.bases[1] = mapa.bases[2]
		mapa.bases[2] = b1
		sobrevivencia.configurar_spawns([mapa.bases[2], mapa.bases[3], Vector2i(mapa.largura / 2, 8)])
	if invasao:
		# a horda sem dono sai do meio e das beiradas longe das bases
		var pts: Array = []
		var meio := Vector2i(mapa.largura / 2, mapa.altura / 2)
		for c in [meio, Vector2i(meio.x, 8), Vector2i(meio.x, mapa.altura - 9), Vector2i(8, meio.y), Vector2i(mapa.largura - 9, meio.y)]:
			var longe := true
			for b in mapa.bases.slice(0, jogadores.size()):
				if Vector2(c - b).length() < mapa.largura * 0.3:
					longe = false
			if longe:
				pts.append(c)
		if pts.is_empty():
			pts.append(meio)
		invasao.configurar_spawns(pts)
	var t1 := Time.get_ticks_msec()
	mundo.add_child(mapa)
	if not desligar.has("terreno"):
		mapa.construir_visual()
	print("mapa %s %dx%d: gerado em %d ms, visual em %d ms" % [tipo_mapa, mapa.largura, mapa.altura, t1 - t0, Time.get_ticks_msec() - t1])
	nav = Navegacao.new(mapa, 3)  # times 0 e 1 + neutros
	ambiente.configurar(self, e, sol, Mapa.TIPOS.get(tipo_mapa, {}).get("bioma", "verde"))
	_criar_pontes()
	for m: Array in mapa.minas_geradas:
		criar_mina(m[0], m[1])
	_criar_reliquias()


func criar_mina(centro: Vector2i, ouro: int, meteoro := false) -> Mina:
	var mina := Mina.new()
	mundo.add_child(mina)
	mina.configurar(self, centro, ouro, meteoro)
	registrar(mina)
	mapa.ocupar(mina, mina.celula, Mina.TAM)
	minas.append(mina)
	if not areas.is_empty():
		for a: AreaJogador in areas:
			a.mina_mudou()
	return mina


## Tira uma mina do mapa (a do meteoro, quando acaba o tempo).
func remover_mina(m: Mina) -> void:
	if not is_instance_valid(m):
		return
	m.ouro = 0
	m.vivo = false
	minas.erase(m)
	mapa.liberar(m.celula, Mina.TAM)
	for a: AreaJogador in areas:
		a.entidade_morreu(m)
		a.mina_mudou()
	m.queue_free()


## Cores repetidas (o perfil escolheu a cor de outro): troca a do outro.
func _ajustar_cores() -> void:
	var fixos: Array = []
	for i in jogadores.size():
		if (config["slots"][i] as Dictionary).has("perfil"):
			fixos.append(jogadores[i])
	for j in jogadores:
		if j in fixos:
			continue
		var perto := func(c: Color) -> bool:
			for o in jogadores:
				if o != j and (o in fixos or jogadores.find(o) < jogadores.find(j)):
					if Vector3(o.cor.r - c.r, o.cor.g - c.g, o.cor.b - c.b).length() < 0.3:
						return true
			return false
		if not perto.call(j.cor):
			continue
		for c: Color in Perfil.CORES:
			if not perto.call(c):
				j.cor = c
				j.nome = Perfil.NOMES_CORES[Perfil.CORES.find(c)]
				j.personalizar({})
				break


## Tremor de câmera para quem está olhando perto de `pos` (só visual).
func tremer(pos: Vector3, forca: float) -> void:
	for a: AreaJogador in areas:
		a.tremer(pos, forca)


func humanos_veem() -> bool:
	for a: AreaJogador in areas:
		if a.jogador != null:
			return true
	return false


## Um Ponte para cada grupo de células de ponte ligadas.
func _criar_pontes() -> void:
	var vistas: Dictionary = {}
	for z in mapa.altura:
		for x in mapa.largura:
			var c0 := Vector2i(x, z)
			if vistas.has(c0) or mapa.tipo_terreno(c0) != Mapa.Terreno.PONTE:
				continue
			var grupo: Array[Vector2i] = []
			var fila: Array[Vector2i] = [c0]
			vistas[c0] = true
			while not fila.is_empty():
				var c: Vector2i = fila.pop_back()
				grupo.append(c)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var v: Vector2i = c + d
					if not vistas.has(v) and mapa.dentro(v) and mapa.tipo_terreno(v) == Mapa.Terreno.PONTE:
						vistas[v] = true
						fila.append(v)
			var p := Ponte.new()
			mundo.add_child(p)
			p.configurar(self, grupo)
			registrar(p)
			pontes.append(p)
			for c in grupo:
				_ponte_da_celula[c] = p


func ponte_em(c: Vector2i) -> Ponte:
	return _ponte_da_celula.get(c)


func reconstruir_ponte(j: Jogador, p: Ponte) -> String:
	if p == null or not is_instance_valid(p):
		return ""
	return p.reconstruir(j)


## Acampamentos de monstros/bandidos guardando as minas de expansão. Quem limpa
## ganha ouro por cada um (recompensa) e a mina fica livre.
func _criar_acampamentos() -> void:
	neutros = Jogador.new(0, 9, "humanos")
	neutros.idx = 9
	neutros.cor = Color("#9a9a9a")
	neutros.nome = "Neutros"
	var bases: Array = []
	for j in jogadores:
		if j.fortaleza():
			bases.append(j.fortaleza().global_position)
	var candidatas: Array = []
	for m: Mina in minas:
		var longe := INF
		for b: Vector3 in bases:
			longe = minf(longe, m.global_position.distance_to(b))
		if longe > mapa.largura * 0.22:
			candidatas.append(m)
	var meio := Vector3(mapa.largura * 0.5, 0, mapa.altura * 0.5)
	candidatas.sort_custom(func(a: Mina, b: Mina) -> bool: return a.global_position.distance_to(meio) < b.global_position.distance_to(meio))
	var maximo := 6 if dois_contra_dois else 4
	var grupos := [["bandido", "bandido", "atirador_sombra"], ["guardiao_ruina", "bandido", "atirador_sombra"],
		["mimico", "bandido", "bandido"], ["bandido", "bandido", "atirador_sombra", "atirador_sombra"]]
	for i in mini(maximo, candidatas.size()):
		var m: Mina = candidatas[i]
		var dir := (meio - m.global_position)
		dir.y = 0
		dir = dir.normalized() if dir.length() > 0.5 else Vector3(1, 0, 0)
		var centro := m.global_position + dir * 3.2
		var lista: Array = []
		var g: Array = grupos[rng.randi() % grupos.size()]
		for k in g.size():
			var ang := TAU * k / g.size()
			var c := mapa.livre_mais_proxima(Mapa.celula_de(centro + Vector3(cos(ang), 0, sin(ang)) * 1.2), 9, 6)
			var u := criar_unidade(g[k], neutros, Mapa.centro_celula(c))
			lista.append(u)
		acampamentos.append({"centro": centro, "unidades": lista, "limpo": false})
	print("acampamentos neutros: %d (minas candidatas %d)" % [acampamentos.size(), candidatas.size()])


## Relíquias em pontos à mesma distância das bases dos dois times.
func _criar_reliquias() -> void:
	var meio := Vector2i(mapa.largura / 2, mapa.altura / 2)
	var k := roundi(mapa.largura * 0.24)
	var pontos: Array
	if dois_contra_dois:
		pontos = [meio + Vector2i(-k, 0), meio + Vector2i(k, 0), meio + Vector2i(0, 0)]
	else:
		pontos = [meio + Vector2i(-k, -k), meio + Vector2i(k, k), meio + Vector2i(0, 0)]
	if mapa.tipo == "vulcao":
		pontos = pontos.slice(0, 2)  # o meio é a cratera
	var tipos := ["ouro", "velocidade", "visao"]
	for i in pontos.size():
		var c: Vector2i = pontos[i]
		if i == 2:
			c = meio + (Vector2i(4, 0) if dois_contra_dois else Vector2i(4, 4))
		c = mapa.livre_mais_proxima(c, 0, 8)
		var r := Reliquia.new()
		mundo.add_child(r)
		r.configurar(self, tipos[i], c)
		reliquias.append(r)


## Bônus das relíquias para cada jogador.
func recalcular_reliquias() -> void:
	for j in jogadores:
		j.mult_ouro = j.mult_ouro_base
		j.mult_visao = 1.0
		j.mult_vel = 1.0
		for r: Reliquia in reliquias:
			if r.dono != j.time:
				continue
			match r.tipo:
				"ouro": j.mult_ouro += 0.2
				"visao": j.mult_visao += 0.3
				"velocidade": j.mult_vel += 0.12


## Mina encostada na pegada (para o extrator).
func mina_colada(celula: Vector2i, tam: Vector2i) -> Mina:
	var r := Rect2i(celula - Vector2i.ONE, tam + Vector2i(2, 2))
	for m: Mina in minas:
		if r.intersects(Rect2i(m.celula, Mina.TAM)):
			return m
	return null


## Redes de canos: cada extrator procura, andando pelos canos do dono, um
## Depósito ou a Fortaleza pronta. Guarda a rota para as pepitas.
func _recalcular_canos() -> void:
	rede_suja = false
	for e: Estrutura in estruturas:
		if not e.info.get("extrator", false):
			continue
		e.conectado = false
		e.rota_canos = PackedVector3Array()
		if not e.vivo or not e.construida:
			continue
		var pai: Dictionary = {}
		var fila: Array[Vector2i] = []
		var achou := Vector2i(-1, -1)
		for x in range(-1, e.tam.x + 1):
			for z in range(-1, e.tam.y + 1):
				var borda := x == -1 or z == -1 or x == e.tam.x or z == e.tam.y
				var canto := (x == -1 or x == e.tam.x) and (z == -1 or z == e.tam.y)
				if borda and not canto:
					var c := e.celula + Vector2i(x, z)
					pai[c] = Vector2i(-9999, -9999)
					fila.append(c)
		var cab := 0
		while cab < fila.size() and achou.x < 0:
			var c := fila[cab]
			cab += 1
			var o = mapa.ocupante.get(c)
			if o == null or not (o is Estrutura) or not is_instance_valid(o):
				continue
			var est := o as Estrutura
			if est.jogador != e.jogador or not est.vivo or not est.construida:
				continue
			if est.info.get("deposito", false):
				achou = c
				break
			if not est.info.get("cano", false):
				continue
			for d in Estrutura.DIRECOES:
				var v := c + d
				if not pai.has(v):
					pai[v] = c
					fila.append(v)
		if achou.x < 0:
			continue
		e.conectado = true
		var rota: Array[Vector3] = []
		var c := achou
		while c.x != -9999:
			rota.push_front(Mapa.centro_celula(c))
			c = pai.get(c, Vector2i(-9999, -9999))
		rota.push_front(e.global_position)
		e.rota_canos = PackedVector3Array(rota)


## Mina acabando/esgotada: avisa quem tira ouro dela.
func avisar_mina(m: Mina, esgotou: bool) -> void:
	for j in jogadores:
		for e: Estrutura in j.estruturas:
			if e.vivo and (e.info.get("deposito", false) or e.info.get("extrator", false)) and m.distancia_borda(e.global_position) < 14.0:
				j.avisar("Uma mina perto da sua base esgotou! Expanda." if esgotou else "Uma mina perto da sua base está acabando.", Color("#ffcf6a"))
				break


func _base_inicial(j: Jogador) -> void:
	var b := mapa.bases[j.idx]
	var forte := criar_estrutura("fortaleza", j, b - Vector2i(2, 2), true)
	# a mina mais perto da base vira infinita: nunca falta ouro para a partida andar
	var mi := mina_mais_proxima(forte.global_position, 40.0)
	if mi and not mi.infinita:
		mi.tornar_infinita()
		print("mina infinita para %s a %.1f m da fortaleza" % [j.nome, mi.distancia_borda(forte.global_position)])
	var coletor: String = Dados.FACCOES[j.faccao]["unidades"][0]
	var basico: String = Dados.FACCOES[j.faccao]["unidades"][1]
	var meio := Vector3(mapa.largura * 0.5, 0, mapa.altura * 0.5)
	var dir := (meio - forte.global_position).normalized()
	for i in 4:
		var p := forte.global_position + dir * 3.2 + Vector3(i - 1.5, 0, 0) * 0.9
		var u := criar_unidade(coletor, j, p)
		j.pop += u.info["pop"]
		var m := mina_mais_proxima(p, 20.0)
		if m:
			u.mandar_coletar(m)
	for i in 2:
		var u := criar_unidade(basico, j, forte.global_position + dir * 4.5 + Vector3(i - 0.5, 0, 0.6))
		j.pop += u.info["pop"]
		u.parar()


# --- Criação ----------------------------------------------------------------------------

## Roda no começo do próximo passo da simulação (no lugar de call_deferred,
## que dispararia em passos diferentes em cada máquina).
func no_proximo_passo(f: Callable) -> void:
	_proximo_passo.append(f)


func registrar(e: Entidade) -> void:
	e.nid = _prox_nid
	_por_nid[_prox_nid] = e
	_prox_nid += 1


func por_nid(n: int) -> Entidade:
	var e = _por_nid.get(n)
	if e == null or not is_instance_valid(e):
		_por_nid.erase(n)
		return null
	return e


func nids(lista: Array) -> Array:
	var r: Array = []
	for e in lista:
		if is_instance_valid(e):
			r.append((e as Entidade).nid)
	return r


func criar_unidade(t: String, j: Jogador, pos: Vector3) -> Unidade:
	var u := Unidade.new()
	mundo.add_child(u)
	u.position = Vector3(pos.x, Mapa.altura_em(pos), pos.z)
	u.configurar(self, j, t)
	registrar(u)
	u.casa = u.position
	if j.nivel_elixir(t) > 0:
		u._mostrar_estrelas()
	if tempo > 1.0 and u.rig:
		# surge com um pulinho (só visual)
		var s0 := u.rig.scale
		u.rig.scale = s0 * 0.35
		var tw := u.rig.create_tween()
		tw.tween_property(u.rig, "scale", s0 * 1.12, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(u.rig, "scale", s0, 0.12)
	unidades.append(u)
	j.unidades.append(u)
	if nevoa:
		nevoa.aplicar(u)  # nasce já escondida se estiver na névoa
	return u


## Compra a próxima estrela de elixir de um tipo de tropa. "" = ok.
func melhorar_com_elixir(j: Jogador, tipo: String) -> String:
	if not Dados.UNIDADES.has(tipo) or not tipo in Dados.itens_aba(1, j.faccao):
		return "Tropa inválida"
	var n := j.nivel_elixir(tipo)
	if n >= Dados.ELIXIR_MAX_NIVEL:
		return "Já tem 3 estrelas"
	var custo := Dados.custo_elixir(tipo, n)
	if j.elixir < custo:
		return "Elixir insuficiente (%d)" % custo
	j.elixir -= custo
	var antes := j.fator_elixir(tipo)
	j.nivel_tropa[tipo] = n + 1
	var depois := j.fator_elixir(tipo)
	for u: Unidade in j.unidades:
		if u.vivo and u.tipo == tipo:
			u.aplicar_elixir(antes, depois)
	if j.humano:
		j.avisar("%s: %s com elixir!" % [Dados.nome(tipo, j.faccao), "★".repeat(n + 1)], Color("#ff8ae6"))
		Som.tocar("elixir_melhora", null, -4.0)
	print("[%.1f] %s melhorou %s para %d estrelas de elixir" % [tempo, j.nome, tipo, n + 1])
	if n + 1 >= Dados.ELIXIR_MAX_NIVEL and estatisticas:
		estatisticas.marcar(j, "elixir_3")
	return ""


## Bomba de elixir destruída: explode logo depois (as vizinhas explodem em cadeia).
func agendar_explosao(pos: Vector3, raio: float, dano: float) -> void:
	_explosoes.append({"pos": pos, "raio": raio, "dano": dano, "t": 0.35})


func _passo_explosoes(dt: float) -> void:
	for ex: Dictionary in _explosoes.duplicate():
		ex["t"] -= dt
		if ex["t"] > 0.0:
			continue
		_explosoes.erase(ex)
		var pos: Vector3 = ex["pos"]
		var raio: float = ex["raio"]
		for e: Entidade in _entidades_em(pos, raio):
			if not e.vivo:
				continue
			var d := e.distancia_borda(pos)
			if d > raio:
				continue
			# tudo em volta leva dano: amigo, inimigo, bicho e prédio
			e.receber_dano(float(ex["dano"]) * lerpf(1.0, 0.45, d / raio), "explosao", null)
		Efeitos.explosao_elixir(self, pos, raio)
		tocar_som("elixir_explode", pos, 2.0)
		tremer(pos, 0.9)


func criar_estrutura(t: String, j: Jogador, celula: Vector2i, pronta := false) -> Estrutura:
	var e := Estrutura.new()
	mundo.add_child(e)
	e.configurar(self, j, t, celula, pronta)
	registrar(e)
	mapa.ocupar(e, celula, e.tam)
	estruturas.append(e)
	j.estruturas.append(e)
	_reconectar(e)
	if nevoa:
		nevoa.aplicar(e)
	if pronta:
		j.recalcular_pop_max()
	return e


func _reconectar(e: Estrutura) -> void:
	e.conectar_vizinhos()
	for d in Estrutura.DIRECOES:
		for x in e.tam.x:
			for z in e.tam.y:
				var v = mapa.ocupante.get(e.celula + Vector2i(x, z) + d)
				if v is Estrutura and v != e and is_instance_valid(v):
					(v as Estrutura).conectar_vizinhos()


## "" se pode construir; senão, o motivo.
func motivo_nao_construir(j: Jogador, t: String, celula: Vector2i) -> String:
	var inf: Dictionary = Dados.ESTRUTURAS[t]
	if not j.requisito_ok(t):
		return "Requer %s" % Dados.nome(Dados.requisito(t), j.faccao)
	if tutorial and j == tutorial.jogador:
		var mot_tut := tutorial.motivo_nao_construir(t, celula)
		if mot_tut != "":
			return mot_tut
	if inf.get("sobre_agua", false):
		if not mapa.cabe_ponte(celula):
			return "Precisa de água com chão dos dois lados"
	elif inf.get("fosso", false):
		if mapa.ocupante.has(celula) or not mapa.construivel(celula):
			return "Só dá para cavar em chão plano livre"
	elif inf.get("cano", false):
		# cano tem prioridade: passa por qualquer chão, por cima das montanhas e
		# dos rios, e derruba árvores e barreiras suas que estiverem no caminho
		if not mapa.dentro(celula):
			return "Fora do mapa"
		if mapa.ocupante.has(celula) and not _cano_derruba(j, mapa.ocupante[celula]):
			return "Lugar ocupado"
		var ter := mapa.tipo_terreno(celula)
		if not (mapa.terreno_livre(celula) or ter in [Mapa.Terreno.ROCHA, Mapa.Terreno.ARVORE, Mapa.Terreno.AGUA]):
			return "O cano não passa por aqui"
	elif inf.get("doca", false):
		if not _cabe_doca(celula, inf["tam"]):
			return "Precisa de chão livre e sem degrau na margem"
	elif not mapa.area_livre(celula, inf["tam"], inf["categoria"] != "barreira"):
		return "Lugar ocupado"
	if inf.get("extrator", false) and mina_colada(celula, inf["tam"]) == null:
		return "Precisa ficar colado numa mina"
	if inf.get("doca", false) and not mapa.agua_vizinha(celula, inf["tam"]):
		return "Precisa ficar na beira da água"
	var tam: Vector2i = inf["tam"]
	var centro := Vector2(celula) + Vector2(tam) * 0.5
	# a doca alcança o dobro: o rio raramente passa colado na base
	if not inf.get("qualquer_lugar", false) and not em_alcance_construcao(j, celula, tam, Dados.RAIO_CONSTRUCAO if (inf.get("doca", false) or inf.get("alcance_extra", false)) else 0.0) \
			and not ((inf.get("cano", false) or inf.get("extrator", false)) and _cano_colado(j, celula, tam)):
		return "Longe demais da sua base"
	for u: Unidade in inimigos_em(Vector3(centro.x, 0, centro.y), maxf(tam.x, tam.y) + 1.0, j.time):
		if not u.eh_estrutura:
			var c := Mapa.celula_de(u.global_position)
			if c.x >= celula.x and c.y >= celula.y and c.x < celula.x + tam.x and c.y < celula.y + tam.y:
				return "Inimigos no caminho"
	return ""


## A pegada fica perto o bastante de algum prédio do jogador (muros não contam)?
## A doca aceita a margem inclinada (só não um penhasco).
func _cabe_doca(celula: Vector2i, tam: Vector2i) -> bool:
	var h0 := Mapa.altura_celula(celula)
	for x in tam.x:
		for z in tam.y:
			var c := celula + Vector2i(x, z)
			if mapa.ocupante.has(c) or not mapa.terreno_livre(c) or mapa.tipo_terreno(c) != Mapa.Terreno.GRAMA:
				return false
			if absf(Mapa.altura_celula(c) - h0) > Mapa.DEGRAU_MAX:
				return false
	return true


## Cano (ou extrator) colado num cano/extrator do jogador: a linha avança em
## cadeia, sem limite de distância da base, para chegar nas minas.
func _cano_colado(j: Jogador, celula: Vector2i, tam: Vector2i) -> bool:
	for x in range(celula.x - 1, celula.x + tam.x + 1):
		for z in range(celula.y - 1, celula.y + tam.y + 1):
			var dentro_x := x >= celula.x and x < celula.x + tam.x
			var dentro_z := z >= celula.y and z < celula.y + tam.y
			if (dentro_x and dentro_z) or (not dentro_x and not dentro_z):
				continue  # só os 4-vizinhos da borda
			var e = mapa.ocupante.get(Vector2i(x, z))
			if e is Estrutura and is_instance_valid(e) and e.jogador == j and e.vivo \
					and (e.info.get("cano", false) or e.info.get("extrator", false)):
				return true
	return false


func em_alcance_construcao(j: Jogador, celula: Vector2i, tam: Vector2i, extra := 0.0) -> bool:
	var centro := Vector2(celula) + Vector2(tam) * 0.5
	for e: Estrutura in j.estruturas:
		if not e.vivo or e.info["categoria"] == "barreira":
			continue
		var c2 := Vector2(e.celula) + Vector2(e.tam) * 0.5
		if centro.distance_to(c2) <= Dados.RAIO_CONSTRUCAO + extra + (e.tam.x + tam.x) * 0.35:
			return true
	return false


## O cano pode passar por cima disto (removendo)? Só barreiras do próprio dono.
func _cano_derruba(j: Jogador, o: Variant) -> bool:
	return o is Estrutura and is_instance_valid(o) and (o as Estrutura).vivo and (o as Estrutura).jogador == j \
		and (o as Estrutura).info["categoria"] == "barreira"


## Abre a célula para o cano: árvore cai, barreira sua é desmontada.
func _abrir_caminho_cano(j: Jogador, celula: Vector2i) -> void:
	if mapa.tipo_terreno(celula) == Mapa.Terreno.ARVORE:
		golpear_arvore(celula, VIDA_ARVORE * 10.0)
	var o = mapa.ocupante.get(celula)
	if _cano_derruba(j, o):
		(o as Estrutura).demolida = true
		(o as Estrutura).morrer(null)


func construir(j: Jogador, t: String, celula: Vector2i) -> String:
	var motivo := motivo_nao_construir(j, t, celula)
	if motivo != "":
		return motivo
	var custo: int = Dados.ESTRUTURAS[t]["custo"]
	if not j.gastar(custo):
		return "Ouro insuficiente"
	if Dados.ESTRUTURAS[t].get("cano", false):
		_abrir_caminho_cano(j, celula)
	criar_estrutura(t, j, celula)
	estatisticas.construiu(j, t)
	tocar_som("comprar", Mapa.centro_celula(celula), -8.0)
	return ""


## Células de uma linha (4-conectada, sem buracos na diagonal).
static func linha_celulas(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = [a]
	var dx := absi(b.x - a.x)
	var dz := absi(b.y - a.y)
	var sx := signi(b.x - a.x)
	var sz := signi(b.y - a.y)
	var p := a
	var ix := 0
	var iz := 0
	while ix < dx or iz < dz:
		var anda_x: bool
		if dx == 0:
			anda_x = false
		elif dz == 0:
			anda_x = true
		else:
			anda_x = (0.5 + ix) / float(dx) < (0.5 + iz) / float(dz)
		if anda_x:
			p.x += sx
			ix += 1
		else:
			p.y += sz
			iz += 1
		res.append(p)
		if res.size() > 200:
			break
	return res


## Constrói uma linha de barreiras. Devolve quantas peças foram feitas.
func construir_linha(j: Jogador, t: String, a: Vector2i, b: Vector2i) -> int:
	var n := 0
	for c in linha_celulas(a, b):
		if construir(j, t, c) == "":
			n += 1
	return n


# --- Melhorias ---------------------------------------------------------------------------

## Fosso pronto: a célula vira água e a obra some.
func encher_fosso(e: Estrutura) -> void:
	if not is_instance_valid(e) or not e.vivo:
		return
	var c := e.celula
	remover_sem_destrocos(e)
	var i := c.y * mapa.largura + c.x
	mapa.alterar_terreno([[c, Mapa.Terreno.AGUA, mapa.nivel[i], false]])
	Efeitos.poeira(self, Mapa.centro_celula(c), 1.0)


## Golpe de machado (ou de garra) numa árvore; quando a vida acaba ela cai e
## a célula vira chão andável.
const VIDA_ARVORE := 70.0
var _vida_arvores: Dictionary = {}  # Vector2i -> vida restante


func golpear_arvore(c: Vector2i, dano: float) -> void:
	if mapa.tipo_terreno(c) != Mapa.Terreno.ARVORE:
		return
	var vida: float = _vida_arvores.get(c, VIDA_ARVORE) - dano
	var pos := Mapa.centro_celula(c)
	Efeitos.folhas(self, pos + Vector3(0, 1.2, 0))
	tocar_som("machado", pos, -10.0)
	if vida > 0.0:
		_vida_arvores[c] = vida
		return
	_vida_arvores.erase(c)
	var i := c.y * mapa.largura + c.x
	mapa.alterar_terreno([[c, Mapa.Terreno.GRAMA, mapa.nivel[i], true]])
	Efeitos.poeira(self, pos, 1.2)
	Efeitos.folhas(self, pos + Vector3(0, 0.8, 0), 30)
	tocar_som("arvore_cai", pos, -4.0)
	Efeitos.arvore_caindo(self, pos, mapa.bioma)


## Tira a estrutura do jogo sem destroços nem crédito de abate.
func remover_sem_destrocos(e: Estrutura) -> void:
	if not e.vivo:
		return
	for u: Unidade in e.guarnicao.duplicate():
		u._sair_guarnicao()
	e.vivo = false
	ao_morrer(e, null)
	if e._bandeira_encontro:
		e._bandeira_encontro.queue_free()
	e.queue_free()


## Paliçada -> Muralha -> Muralha Reforçada, no mesmo lugar.
func evoluir(j: Jogador, e: Estrutura) -> String:
	var para: String = e.info.get("evolui", "")
	if para == "" or e.jogador != j or not e.vivo:
		return "Não evolui"
	if not e.construida:
		return "Ainda em obra"
	if not j.requisito_ok(para):
		return "Requer %s" % Dados.nome(Dados.requisito(para), j.faccao)
	if not j.gastar(Dados.custo_evolucao(e.tipo)):
		return "Ouro insuficiente"
	var frac := e.hp / e.hp_max
	var c := e.celula
	var oleo := e.caldeirao
	remover_sem_destrocos(e)
	var n := criar_estrutura(para, j, c)
	n.hp = n.hp_max * clampf(frac * 0.5, 0.1, 0.5)
	if oleo:
		n.instalar_caldeirao()
	tocar_som("comprar", n.global_position, -8.0)
	return ""


func melhorar_torre(j: Jogador, e: Estrutura, i: int) -> String:
	if e.jogador != j or not e.vivo or not e.pode_ramo():
		return "Já melhorada"
	if not j.gastar(Dados.custo_ramo(e.tipo)):
		return "Ouro insuficiente"
	e.aplicar_ramo(i)
	tocar_som("ui_ok", e.global_position, -6.0)
	return ""


func instalar_caldeirao(j: Jogador, e: Estrutura) -> String:
	if e.jogador != j or not e.vivo or not e.info.get("caldeirao", false) or e.caldeirao:
		return "Já tem caldeirão"
	if not e.construida:
		return "Ainda em obra"
	if not j.gastar(Dados.CALDEIRAO["custo"]):
		return "Ouro insuficiente"
	e.instalar_caldeirao()
	return ""


func alternar_ponte(j: Jogador, e: Estrutura) -> String:
	if e.jogador != j or not e.vivo or not e.info.get("sobre_agua", false) or not e.construida:
		return "Indisponível"
	e.alternar_ponte()
	return ""


## Alcance das torres (a noite e a chuva mexem nisso mais tarde).
func mult_alcance_torre(_e: Estrutura) -> float:
	return 1.0


## Ouro de volta ao demolir: 20% do custo (obra ainda em andamento: 90%).
static func reembolso_demolir(e: Estrutura) -> int:
	var custo: int = e.info.get("custo", 0)
	return int(custo * (Dados.REEMBOLSO_DEMOLIR if e.construida else 0.9))


func demolir(e: Estrutura) -> String:
	if not e.vivo:
		return ""
	if tutorial and e.jogador == tutorial.jogador:
		var mot_d := tutorial.motivo_nao_demolir(e)
		if mot_d != "":
			return mot_d
	if e.tipo == "fortaleza" and e.jogador.contar("fortaleza") <= 1:
		return "Não dá para derrubar a última Fortaleza"
	var volta := reembolso_demolir(e)
	e.jogador.ouro += volta
	e.demolida = true  # desmonta com cuidado: a bomba de elixir não explode
	if e.jogador.humano and volta > 0:
		Efeitos.texto(self, e.global_position + Vector3(0, 1.5, 0), "+%d" % volta, Color("#ffd870"), 40)
	e.morrer(null)
	return ""


## "" se entrou na fila; senão, o motivo.
func treinar(j: Jogador, t: String) -> String:
	var inf: Dictionary = Dados.UNIDADES[t]
	if not j.requisito_ok(t):
		return "Requer %s" % Dados.nome(Dados.requisito(t), j.faccao)
	if inf.get("heroi", false) and tem_heroi(j):
		return "Só um herói por vez"
	if inf.get("barco", false) and mapa.congelado:
		return "A água está congelada"
	var predio := Dados.predio_da_unidade(t)
	var melhor: Estrutura = null
	for e: Estrutura in j.estruturas:
		if e.tipo == predio and e.construida and e.vivo and e.fila.size() < 6:
			if melhor == null or e.fila.size() < melhor.fila.size():
				melhor = e
	if melhor == null:
		return "Precisa de %s" % Dados.nome(predio, j.faccao)
	if j.pop + int(inf["pop"]) > j.pop_max:
		return "População cheia: construa %s" % Dados.nome("fazenda", j.faccao)
	if not j.gastar(inf["custo"]):
		return "Ouro insuficiente"
	j.pop += inf["pop"]
	melhor.enfileirar(t)
	return ""


# --- Comandos -----------------------------------------------------------------------------
## Toda ordem de jogador (interface ou IA) passa por aqui como uma lista simples
## (nome + argumentos, entidades por nid). Sozinho: roda na hora e devolve o erro.
## Em rede: vai para o lockstep e roda no mesmo passo nas duas máquinas.

func cmd(j: Jogador, c: Array) -> String:
	if rede and j.idx == rede.local_idx:
		rede.enfileirar(c)
		return ""
	return executar_comando(j, c)


func _minhas(j: Jogador, lista: Array, tipo_classe: String = "") -> Array:
	var r: Array = []
	for n in lista:
		var e := por_nid(int(n))
		if e == null or not e.vivo or e.jogador != j:
			continue
		if tipo_classe == "u" and (not e is Unidade or (e as Unidade).a_bordo != null):
			continue
		if tipo_classe == "e" and not e is Estrutura:
			continue
		r.append(e)
	return r


func executar_comando(j: Jogador, c: Array) -> String:
	if c.is_empty() or j.eliminado:
		return ""
	if tutorial and j == tutorial.jogador:
		tutorial.registrar_comando(c)
	match String(c[0]):
		"mover":  # [nids, pos, atacar_mover] em formação
			formacao_mover(_minhas(j, c[1], "u"), c[2], bool(c[3]))
		"ir":  # [nids, pos, atacar_mover] cada um direto ao ponto (IA)
			for u: Unidade in _minhas(j, c[1], "u"):
				if bool(c[3]):
					u.mandar_atacar_mover(c[2])
				else:
					u.mandar_mover(c[2])
		"atacar":
			var alvo := por_nid(int(c[2]))
			if alvo and (alvo.vivo or alvo is Ponte) and alvo.inimigo_de(j.time):
				for u: Unidade in _minhas(j, c[1], "u"):
					u.mandar_atacar(alvo)
		"coletar":  # [nids, mina, pos]
			var m := por_nid(int(c[2])) as Mina
			var resto: Array = []
			for u: Unidade in _minhas(j, c[1], "u"):
				if m and u.eh_coletor():
					u.mandar_coletar(m)
				else:
					resto.append(u)
			if not resto.is_empty():
				formacao_mover(resto, c[3], false)
		"guarnecer":  # [nids, estrutura, pos, atacar_mover]
			var est := por_nid(int(c[2])) as Estrutura
			var resto: Array = []
			var vagas := est.capacidade_guarnicao() - est.guarnicao.size() if est and est.jogador == j and est.vivo else 0
			for u: Unidade in _minhas(j, c[1], "u"):
				if vagas > 0 and u.pode_guarnecer():
					u.mandar_entrar(est)
					vagas -= 1
				else:
					resto.append(u)
			if not resto.is_empty():
				formacao_mover(resto, c[3], bool(c[4]))
		"entrar":
			var est2 := por_nid(int(c[2])) as Estrutura
			if est2 and est2.jogador == j:
				for u: Unidade in _minhas(j, c[1], "u"):
					u.mandar_entrar(est2)
		"parar":
			for u: Unidade in _minhas(j, c[1], "u"):
				u.parar()
		"encontro":
			for e: Estrutura in _minhas(j, c[1], "e"):
				e.definir_encontro(c[2])
		"esvaziar":
			for e: Estrutura in _minhas(j, c[1], "e"):
				e.esvaziar_guarnicao()
			for u: Unidade in _minhas(j, c[2], "u"):
				if u.guarnicao != null:
					u.mandar_mover(u.guarnicao.global_position + Vector3(0, 0, u.guarnicao.tam.y * 0.5 + 1.0))
		"construir":
			return construir(j, c[1], c[2])
		"elixir":  # [tipo de tropa]: compra a próxima estrela de elixir
			return melhorar_com_elixir(j, String(c[1]))
		"derrubar":  # [nids, célula da árvore]
			var ca: Vector2i = c[2]
			if mapa.tipo_terreno(ca) != Mapa.Terreno.ARVORE:
				return "Não há árvore aí"
			for u: Unidade in _minhas(j, c[1], "u"):
				u.mandar_derrubar(ca)
		"linha":
			if construir_linha(j, c[1], c[2], c[3]) == 0:
				var motivo := motivo_nao_construir(j, c[1], c[2])
				return motivo if motivo != "" else "Ouro insuficiente"
		"demolir":
			var erro_d := ""
			for e: Estrutura in _minhas(j, c[1], "e"):
				var r_d := demolir(e)
				if r_d != "":
					erro_d = r_d
			return erro_d
		"treinar":
			return treinar(j, c[1])
		"cancelar":
			cancelar_treino(j, c[1])
		"evoluir", "caldeirao", "ponte_lev", "ramo":
			var erro := ""
			var feitos := 0
			for e: Estrutura in _minhas(j, c[1], "e"):
				var r := ""
				match String(c[0]):
					"evoluir": r = evoluir(j, e)
					"caldeirao": r = instalar_caldeirao(j, e)
					"ponte_lev": r = alternar_ponte(j, e)
					"ramo": r = melhorar_torre(j, e, int(c[2]))
				if r == "":
					feitos += 1
				elif erro == "":
					erro = r
			return "" if feitos > 0 else erro
		"hab":
			var h := por_nid(int(c[1])) as Unidade
			return usar_habilidade(j, h, int(c[2]), c[3])
		"poder":
			return usar_poder(j, c[1])
		"formacao":
			definir_formacao(j, _minhas(j, c[1], "u"), int(c[2]))
		"reconstruir":
			return reconstruir_ponte(j, por_nid(int(c[1])) as Ponte)
		"embarcar":  # [nids, barco]
			var b := por_nid(int(c[2])) as Unidade
			if b == null or b.jogador != j or not b.barco or not b.vivo:
				return ""
			var vagas := b.capacidade_barco() - b.carga_barco.size()
			if vagas <= 0:
				return "O barco está cheio"
			for u: Unidade in _minhas(j, c[1], "u"):
				if vagas > 0 and u.pode_embarcar():
					u.mandar_embarcar(b)
					vagas -= 1
		"desembarcar":  # [nids de barcos, pos, aqui, atacar]
			var erro_d := ""
			var feitos_d := 0
			for b: Unidade in _minhas(j, c[1], "u"):
				if not b.barco:
					continue
				if bool(c[3]):
					var r := b.desembarcar(Vector3.INF)
					if r == "":
						feitos_d += 1
					elif erro_d == "":
						erro_d = r
				else:
					b.mandar_desembarcar(c[2], bool(c[4]))
					feitos_d += 1
			return "" if feitos_d > 0 else erro_d
		"comprar":
			return eventos.comprar(j, String(c[1])) if eventos else ""
	return ""


## Leva as unidades até g em formação (linha, cunha ou quadrado, conforme a do
## primeiro): corpo a corpo na frente, de longe atrás, de frente para o destino.
func formacao_mover(unidades: Array, g: Vector3, atacar_mover: bool) -> void:
	var n := unidades.size()
	if n == 0:
		return
	var tipo_f: int = (unidades[0] as Unidade).formacao
	var lado := ceili(sqrt(float(n)))
	if tipo_f == 1:
		lado = mini(n, maxi(4, ceili(n / 2.0)))
	var linhas := ceili(float(n) / lado)
	var esp := 0.95 if tipo_f == 3 else 1.1
	var centro := Vector3.ZERO
	for u: Unidade in unidades:
		centro += u.global_position
	centro /= maxf(1.0, n)
	var frente := Vector3(g.x - centro.x, 0, g.z - centro.z)
	frente = frente.normalized() if frente.length() > 0.5 else Vector3(0, 0, 1)
	var direita := Vector3(frente.z, 0, -frente.x)
	unidades.sort_custom(func(a: Unidade, b: Unidade) -> bool:
		var fa := a.alcance < 2.5
		var fb := b.alcance < 2.5
		if fa != fb:
			return fa
		var da := a.global_position.distance_squared_to(g)
		var db := b.global_position.distance_squared_to(g)
		if da != db:
			return da < db
		return a.nid < b.nid)
	for i in n:
		var u: Unidade = unidades[i]
		var lx: float
		var lz: float
		if tipo_f == 2:
			var fila := floori((sqrt(8.0 * i + 1.0) - 1.0) * 0.5)
			var pos_f := i - fila * (fila + 1) / 2
			lx = (pos_f - fila * 0.5) * esp * 1.2
			lz = -fila * esp
		else:
			lx = (i % lado - (lado - 1) * 0.5) * esp
			lz = -(i / lado - (linhas - 1) * 0.5) * esp
		var d := g + direita * lx + frente * lz
		var cel := mapa.livre_mais_proxima(Mapa.celula_de(d), u.time, 4)
		if cel != Mapa.celula_de(d):
			d = Mapa.centro_celula(cel)
		if atacar_mover:
			u.mandar_atacar_mover(d)
		else:
			u.mandar_mover(d)


func tem_heroi(j: Jogador) -> bool:
	for u: Unidade in j.unidades:
		if u.vivo and u.heroi:
			return true
	for e: Estrutura in j.estruturas:
		for t in e.fila:
			if Dados.UNIDADES[t].get("heroi", false):
				return true
	return false


func heroi_de(j: Jogador) -> Unidade:
	for u: Unidade in j.unidades:
		if u.vivo and u.heroi:
			return u
	return null


## Comandos de herói, poder e formação (passam por aqui para a rede repetir igual).
func usar_habilidade(j: Jogador, u: Unidade, i: int, ponto: Vector3) -> String:
	if u == null or not is_instance_valid(u) or u.jogador != j:
		return ""
	return Habilidades.usar(self, u, i, ponto)


func usar_poder(j: Jogador, ponto: Vector3) -> String:
	return Habilidades.poder(self, j, ponto)


func definir_formacao(j: Jogador, lista: Array, f: int) -> void:
	for u in lista:
		if u is Unidade and is_instance_valid(u) and u.jogador == j:
			(u as Unidade).formacao = f


func cancelar_treino(j: Jogador, t: String) -> bool:
	for e: Estrutura in j.estruturas:
		if e.vivo and t in e.fila:
			var i := e.fila.rfind(t)
			e.fila.remove_at(i)
			if i == 0:
				e.t_fila = 0.0
			j.ouro += int(Dados.UNIDADES[t]["custo"])
			j.pop -= Dados.UNIDADES[t]["pop"]
			return true
	return false


func na_fila(j: Jogador, t: String) -> int:
	var n := 0
	for e: Estrutura in j.estruturas:
		if e.vivo:
			n += e.fila.count(t)
	return n


func progresso_treino(j: Jogador, t: String) -> float:
	var melhor := 0.0
	for e: Estrutura in j.estruturas:
		if e.vivo and not e.fila.is_empty() and e.fila[0] == t:
			melhor = maxf(melhor, e.progresso_fila())
	return melhor


# --- Consultas ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _captura != "":
		_t_captura -= delta / maxf(0.01, Engine.time_scale)
		if _t_captura <= 0.0:
			_captura_pendente()
	Unidade.prof = Unidade._acum * 0.1 + Unidade.prof * 0.9
	Unidade._acum = 0.0
	if rede:
		rede.processar_rede()


func _physics_process(delta: float) -> void:
	if get_tree().paused or desligar.has("partida") or mapa == null:
		return
	var dt := delta
	if rede:
		if not rede.pode_avancar(tick):
			return
		rede.aplicar_comandos(tick)
		dt = PASSO
	var __t := Time.get_ticks_usec()
	_passo(dt)
	if rede:
		rede.depois_do_passo(tick)
	tick += 1
	_prof_partida = lerpf(_prof_partida, float(Time.get_ticks_usec() - __t), 0.1)


## Um passo da simulação: a partida, depois unidades, estruturas, projéteis e pontes,
## sempre nessa ordem (a mesma nas duas máquinas).
func _passo(dt: float) -> void:
	if not _proximo_passo.is_empty():
		var fila := _proximo_passo.duplicate()
		_proximo_passo.clear()
		for f: Callable in fila:
			f.call()
	_processo(dt)
	for u: Unidade in unidades.duplicate():
		if is_instance_valid(u):
			u.passo(dt)
	for e: Estrutura in estruturas.duplicate():
		if is_instance_valid(e):
			e.passo(dt)
	for pr: Projetil in projeteis.duplicate():
		if is_instance_valid(pr):
			pr.passo(dt)
	for pt: Ponte in pontes:
		pt.passo(dt)


var _prof_partida := 0.0


func _processo(delta: float) -> void:
	tempo += delta
	if nevoa:
		nevoa.processar(delta)
	# sombras acompanham o zoom da primeira tela (mais longe = sombra até mais longe)
	if sol and not areas.is_empty():
		var z: float = (areas[0] as AreaJogador).zoom
		sol.directional_shadow_max_distance = clampf(z * 2.6, 45.0, 170.0 if qualidade == "alta" else 120.0)
	_baldes.clear()
	for u: Unidade in unidades:
		_por_balde(u)
	for e: Estrutura in estruturas:
		_por_balde(e)
	for j in jogadores:
		for e: Entidade in j.unidades:
			e.atualizar_barra((e as Unidade).selecionado)
		for e: Entidade in j.estruturas:
			e.atualizar_barra((e as Estrutura).selecionado)
	if rede_suja:
		_recalcular_canos()
	if not efeitos_ativos.is_empty():
		Habilidades.processar(self, delta)
	if estatisticas:
		estatisticas.processar(delta)
	if eventos:
		eventos.processar(delta)
	if fauna:
		fauna.processar(delta)
	if vulcao:
		vulcao.processar(delta)
	if not _explosoes.is_empty():
		_passo_explosoes(delta)
	for m: Mina in minas:
		if m.infinita:
			m.passo_renda(delta)
	if sobrevivencia:
		sobrevivencia.processar(delta)
	if invasao:
		invasao.processar(delta)
	if regras:
		regras.processar(delta)
	if tutorial:
		tutorial.processar(delta)
	if ambiente:
		ambiente.processar(delta)
	for j in jogadores:
		j.t_poder = maxf(0.0, j.t_poder - delta)
	_t_reliquias -= delta
	if _t_reliquias <= 0.0:
		_t_reliquias = 0.5
		for r: Reliquia in reliquias:
			r.atualizar(0.5)
	_t_checar -= delta
	if _t_checar <= 0.0:
		_t_checar = 1.0
		_checar_eliminacoes()
		_musica()
		if _log and int(tempo) % 10 == 0:
			_registrar()


func _por_balde(e: Entidade) -> void:
	var k := Vector2i(floori(e.global_position.x / BALDE), floori(e.global_position.z / BALDE))
	if not _baldes.has(k):
		_baldes[k] = []
	_baldes[k].append(e)


func _entidades_em(pos: Vector3, r: float) -> Array:
	var res: Array = []
	var r_busca := r + 2.5  # estruturas grandes: o centro pode estar fora do raio
	var a := Vector2i(floori((pos.x - r_busca) / BALDE), floori((pos.z - r_busca) / BALDE))
	var b := Vector2i(floori((pos.x + r_busca) / BALDE), floori((pos.z + r_busca) / BALDE))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			var lista = _baldes.get(Vector2i(x, z))
			if lista != null:
				# a IA e a interface consultam entre dois passos: pula quem já saiu da memória
				for e in lista:
					if is_instance_valid(e):
						res.append(e)
	return res


## Inimigos (unidades e estruturas) com a borda dentro do raio.
func inimigos_em(pos: Vector3, r: float, time: int) -> Array:
	var res: Array = []
	for e: Entidade in _entidades_em(pos, r):
		if e.vivo and e.inimigo_de(time) and e.distancia_borda(pos) <= r and not e.escondida():
			res.append(e)
	return res


func aliados_em(pos: Vector3, r: float, time: int) -> Array:
	var res: Array = []
	for e: Entidade in _entidades_em(pos, r):
		if e.vivo and not e.eh_estrutura and e.time == time and e.global_position.distance_to(pos) <= r:
			res.append(e)
	return res


func estruturas_aliadas_em(pos: Vector3, r: float, time: int) -> Array:
	var res: Array = []
	for e: Entidade in _entidades_em(pos, r):
		if e.vivo and e.eh_estrutura and e.time == time and e.distancia_borda(pos) <= r:
			res.append(e)
	return res


## Empurrão para longe de unidades muito próximas (evita amontoar).
func separacao(u: Unidade) -> Vector3:
	var f := Vector3.ZERO
	var p := u.global_position
	var k := Vector2i(floori(p.x / BALDE), floori(p.z / BALDE))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var lista = _baldes.get(Vector2i(x, z))
			if lista == null:
				continue
			for o: Entidade in lista:
				if o == u or o.eh_estrutura or not o.vivo or (o as Unidade).guarnicao != null:
					continue
				var d := Vector3(p.x - o.global_position.x, 0, p.z - o.global_position.z)
				var minimo := u.raio + o.raio
				var dist := d.length()
				if dist < minimo and dist > 0.0001:
					f += d / dist * (minimo - dist) * 6.0
				elif dist <= 0.0001:
					f += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	return f


func mina_mais_proxima(pos: Vector3, rmax: float) -> Mina:
	var melhor: Mina = null
	var melhor_d := rmax
	for m: Mina in minas:
		if m.ouro <= 0:
			continue
		var d := m.distancia_borda(pos)
		if d < melhor_d:
			melhor_d = d
			melhor = m
	return melhor


func deposito_mais_proximo(j: Jogador, pos: Vector3) -> Estrutura:
	var melhor: Estrutura = null
	var melhor_d := INF
	for e: Estrutura in j.estruturas:
		if e.vivo and e.construida and e.info.get("deposito", false):
			var d := e.distancia_borda(pos)
			if d < melhor_d:
				melhor_d = d
				melhor = e
	return melhor


# --- Dano e morte ---------------------------------------------------------------------------

func causar_dano(atacante: Entidade, alvo: Entidade, dano: float, tipo_dano: String, area: float,
		pos: Vector3, extra: Dictionary = {}) -> float:
	if ambiente:
		dano *= ambiente.mult_dano(tipo_dano)
	if alvo is Ponte:
		var dp := alvo.receber_dano(dano, tipo_dano, atacante) if alvo.vivo else 0.0
		if area > 0.0 and atacante != null and is_instance_valid(atacante):
			causar_dano_area(atacante, atacante.time, dano, tipo_dano, area, pos, extra)
		return dp
	if area > 0.0:
		var time := atacante.time if atacante != null and is_instance_valid(atacante) else (alvo.time + 1) % 2
		return causar_dano_area(atacante, time, dano, tipo_dano, area, pos, extra)
	if alvo == null or not is_instance_valid(alvo) or not alvo.vivo:
		return 0.0
	var d := alvo.receber_dano(dano, tipo_dano, atacante)
	_depois_do_dano(atacante, alvo, d, extra)
	return d


func causar_dano_area(atacante: Entidade, time: int, dano: float, tipo_dano: String, area: float,
		pos: Vector3, extra: Dictionary = {}) -> float:
	var total := 0.0
	var atk: Entidade = atacante if atacante != null and is_instance_valid(atacante) else null
	for e: Entidade in inimigos_em(pos, area, time):
		if e is Unidade and (e as Unidade).guarnicao != null:
			continue
		var d := e.receber_dano(dano, tipo_dano, atk)
		_depois_do_dano(atk, e, d, extra)
		total += d
	return total


func _depois_do_dano(atacante: Entidade, alvo: Entidade, d: float, extra: Dictionary) -> void:
	if d <= 0.0:
		return
	var lento: float = extra.get("lento", 0.0)
	if atacante != null and atacante.jogador != null and atacante.jogador.faccao == "afogados":
		lento = maxf(lento, 0.15)
	if lento > 0.0 and is_instance_valid(alvo) and alvo.vivo and not alvo.eh_estrutura:
		alvo.aplicar_lento(lento, 2.2)
	if atacante is Unidade and atacante.vivo:
		var roubo: float = extra.get("roubo", 0.0)
		if atacante.jogador.faccao == "corrompidos":
			roubo += 0.15
		if atacante.has_meta("vampiro"):
			roubo += float(atacante.get_meta("vampiro"))
		if roubo > 0.0:
			atacante.curar(d * roubo)


func ao_morrer(e: Entidade, atacante: Entidade) -> void:
	var j := e.jogador
	if regras:
		regras.ao_morrer(e, atacante)
	if e is Unidade:
		if sobrevivencia:
			sobrevivencia.ao_morrer(e as Unidade)
		if invasao:
			invasao.ao_morrer(e as Unidade)
		unidades.erase(e)
		if j:
			j.unidades.erase(e)
			if not e.has_meta("invocado"):
				j.pop -= int(e.info.get("pop", 0))
			j.mortes += 1
		if atacante is Unidade and is_instance_valid(atacante) and atacante.vivo:
			(atacante as Unidade).ganhar_abate()
			if atacante.jogador and atacante.jogador.faccao == "feras":  # devoram a presa
				(atacante as Unidade).curar(atacante.hp_max * 0.2)
			estatisticas.abate(atacante as Unidade, e)
		var premio: int = e.get_meta("premio") if e.has_meta("premio") else e.info.get("recompensa", 0)
		if premio > 0 and atacante != null and is_instance_valid(atacante) and atacante.jogador != null and atacante.jogador != neutros:
			atacante.jogador.receber_ouro(premio)
			Efeitos.brilho_cura(self, e.global_position, Color("#ffd23f"))
			if atacante.jogador.humano:
				Efeitos.texto(self, e.global_position, "+%d" % premio, Color("#ffd870"), 52)
			_checar_acampamentos(atacante.jogador)
		tocar_som(_som_morte(e as Unidade), e.global_position, -8.0)
		var u := e as Unidade
		if u.info.get("caravana", false) and u.carga > 0 and atacante != null and is_instance_valid(atacante) and atacante.jogador != null:
			atacante.jogador.receber_ouro(u.carga)
			atacante.jogador.avisar("Caravana inimiga saqueada: +%d de ouro!" % u.carga, Color("#ffd870"))
			estatisticas.marcar(atacante.jogador, "saqueador")
			if j:
				j.avisar("Uma caravana foi saqueada!", Color("#ff7a5a"))
		# Corrompidos: o morto pode levantar como Eco
		if atacante != null and is_instance_valid(atacante) and atacante.jogador != null \
				and atacante.jogador.faccao == "corrompidos" and e.tipo != "eco" and rng.randf() < 0.25:
			var eco := criar_unidade("eco", atacante.jogador, e.global_position)
			eco.set_meta("invocado", true)
			eco.mandar_atacar_mover(e.global_position)
			Efeitos.brilho_cura(self, e.global_position, Color("#c070ff"))
	elif e is Estrutura:
		var est := e as Estrutura
		estruturas.erase(e)
		mapa.liberar(est.celula, est.tam)
		if est.info.get("cano", false) or est.info.get("extrator", false) or est.info.get("deposito", false):
			rede_suja = true
		if j:
			j.estruturas.erase(e)
			for t in est.fila:
				j.pop -= int(Dados.UNIDADES[t]["pop"])
			est.fila.clear()
			j.recalcular_pop_max()
		for d in Estrutura.DIRECOES:
			for x in est.tam.x:
				for z in est.tam.y:
					var v = mapa.ocupante.get(est.celula + Vector2i(x, z) + d)
					if v is Estrutura and is_instance_valid(v):
						(v as Estrutura).conectar_vizinhos()
	if atacante != null and is_instance_valid(atacante) and atacante.jogador != null:
		atacante.jogador.abates += 1
	for a: AreaJogador in areas:
		a.entidade_morreu(e)


func _checar_acampamentos(quem: Jogador) -> void:
	for a: Dictionary in acampamentos:
		if a["limpo"]:
			continue
		var vivos: Array = (a["unidades"] as Array).filter(func(u) -> bool: return is_instance_valid(u) and u.vivo)
		if vivos.is_empty():
			a["limpo"] = true
			if quem.humano:
				quem.avisar("Acampamento limpo! A mina ao lado está livre.", Color("#ffd870"))


func _checar_eliminacoes() -> void:
	if terminou:
		return
	if tutorial:
		var j0 := jogadores[0]
		if not j0.eliminado:
			var tem_p := false
			for e: Estrutura in j0.estruturas:
				if e.vivo and e.info["categoria"] != "barreira":
					tem_p = true
					break
			if not tem_p:
				j0.eliminado = true
				_fim_de_jogo(1)
		return
	for j in jogadores:
		if j.eliminado:
			continue
		var tem := false
		for e: Estrutura in j.estruturas:
			if e.vivo and e.info["categoria"] != "barreira":
				tem = true
				break
		if not tem or (regras and regras.perdeu(j)):
			j.eliminado = true
			for u: Unidade in j.unidades.duplicate():
				u.morrer(null)
			for e: Estrutura in j.estruturas.duplicate():
				e.morrer(null)
			for o in jogadores:
				o.avisar(regras.texto_eliminado(j) if regras else "%s foi eliminado!" % j.nome, j.cor)
	if sobrevivencia:
		if jogadores.all(func(j: Jogador) -> bool: return j.eliminado):
			_fim_de_jogo(1)
		return
	for t in 2:
		var vivos := 0
		for j in jogadores:
			if j.time == t and not j.eliminado:
				vivos += 1
		if vivos == 0:
			_fim_de_jogo(1 - t)
			return


## Fim pela regra do modo (colina, corrida do ouro, blitz, vitória contra a horda).
func encerrar(time_vencedor: int) -> void:
	if not terminou:
		_fim_de_jogo(time_vencedor)


func vitoria_por_abandono(time_vencedor: int) -> void:
	if not terminou:
		_fim_de_jogo(time_vencedor)


## Resumo do estado para comparar as duas máquinas na rede (dessincronia).
func hash_estado() -> int:
	var h := tick * 31 + unidades.size() * 7919 + estruturas.size() * 104729
	for j in jogadores:
		h = (h * 131 + j.ouro + j.pop * 17) & 0x7fffffffffff
	for u: Unidade in unidades:
		h = (h * 31 + roundi(u.global_position.x * 64.0) * 3 + roundi(u.global_position.z * 64.0) * 5 + roundi(u.hp * 4.0) + u.nid) & 0x7fffffffffff
	for e: Estrutura in estruturas:
		h = (h * 31 + roundi(e.hp * 4.0) + e.nid + roundi(e.progresso * 1000.0)) & 0x7fffffffffff
	return h


## Som de morte conforme quem caiu: bicho, máquina/ferro, goblin ou gente.
func _som_morte(u: Unidade) -> String:
	if u.info.has("fauna") or u.rig.locomocao == RigVoxel.Locomocao.QUADRUPEDE and u.jogador and u.jogador.faccao == "feras":
		return "morte_bicho"
	if u.rig.estilo_morte == RigVoxel.Morte.EXPLODIR or u.info.get("slot", "") == "cerco" or (u.jogador and u.jogador.faccao == "forjados" and u.tipo_dano == "cerco"):
		return "morte_metal"
	if u.jogador and u.jogador.faccao == "goblins":
		return "morte_goblin"
	if u.jogador and u.jogador.faccao in ["magicos", "corrompidos", "afogados"]:
		return "morte_desmontar"
	return "morte_grito"


func _fim_de_jogo(time_vencedor: int) -> void:
	terminou = true
	if estatisticas:
		estatisticas.fim(time_vencedor)
	if sobrevivencia:
		var sv := sobrevivencia
		sv.recorde = Conquistas.registrar_recorde(sv.variante, sv.valor_recorde())
		print("SOBREVIVÊNCIA (%s): %d ondas vencidas (onda %d) · chefes %d · abates %d · %.0f s aguentados%s" % [sv.variante,
			sv.vencidas, sv.onda, sv.chefes_mortos, sv.abates, sv.tempo_aguentado(), " · VITÓRIA" if sv.venceu else ""])
	if regras and regras.regra != "conquista":
		print("REGRA %s: pontos %s%s" % [regras.regra, str(regras.pontos), (" · " + regras.motivo) if regras.motivo != "" else ""])
	_fim = TelaFim.criar(self, time_vencedor)
	add_child(_fim)
	var humano_venceu := false
	for j in jogadores:
		if j.humano and j.time == time_vencedor:
			humano_venceu = true
	Som.tocar("vitoria" if humano_venceu else "derrota", null, -2.0, 1.0, 0.0)
	# quem venceu comemora (só visual)
	for u: Unidade in unidades:
		if is_instance_valid(u) and u.vivo and u.time == time_vencedor and u.rig and u.rig.locomocao == RigVoxel.Locomocao.BIPEDE:
			var k := u.nid % 3
			u.rig.tocar(RigVoxel.Estado.MAGIA if k == 0 else (RigVoxel.Estado.GIRO if k == 1 else RigVoxel.Estado.FORTE))
	print("FIM: time %d venceu em %.0f s" % [time_vencedor, tempo])
	for j in jogadores:
		print("  %s (%s): coletou %d, abates %d, perdas %d" % [j.nome, j.faccao, j.ouro_coletado, j.abates, j.mortes])


func _musica() -> void:
	var luta := 0.0
	for a: AreaJogador in areas:
		var foco := a.foco_mundo()
		for e: Entidade in _entidades_em(foco, 14.0):
			if not e.eh_estrutura and tempo - e.t_ultimo_dano < 3.0:
				luta += 0.15
	Som.combate(clampf(luta, 0.0, 1.0))


# --- Som --------------------------------------------------------------------------------------

func tocar_som(nome: String, pos: Vector3, volume := 0.0) -> void:
	var d := INF
	for a: AreaJogador in areas:
		d = minf(d, Vector2(pos.x, pos.z).distance_to(Vector2(a.foco_mundo().x, a.foco_mundo().z)))
	var att := clampf(1.0 - (d - 12.0) / 26.0, 0.0, 1.0)
	if att <= 0.02:
		return
	Som.tocar(nome, null, volume + linear_to_db(att))


func visivel_para_humanos(pos: Vector3) -> bool:
	for a: AreaJogador in areas:
		if a.jogador != null and Vector2(pos.x, pos.z).distance_to(Vector2(a.foco_mundo().x, a.foco_mundo().z)) < 16.0:
			return true
	return false


# --- Pausa e fim --------------------------------------------------------------------------------

func alternar_pausa() -> void:
	if terminou:
		return
	if _menu_pausa != null:
		_menu_pausa.queue_free()
		_menu_pausa = null
		get_tree().paused = false
		return
	get_tree().paused = rede == null  # em rede o jogo não para (o outro continua)
	_menu_pausa = TelaFim.criar_pausa(self)
	add_child(_menu_pausa)


func voltar_ao_menu() -> void:
	if rede:
		rede.sair()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(CENA_MENU)


func reiniciar() -> void:
	if rede:
		voltar_ao_menu()
		return
	get_tree().paused = false
	get_tree().reload_current_scene()


func _captura_pendente() -> void:
	var arq := _captura
	_captura = ""
	await RenderingServer.frame_post_draw
	_captura = arq
	_salvar_captura()


func _salvar_captura() -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(_captura)
	print("captura salva: ", _captura, " t=", tempo)
	_captura = ""
	get_tree().quit()
