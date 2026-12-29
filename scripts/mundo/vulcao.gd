class_name Vulcao
extends RefCounted
## O vulcão da Caldeira de Brasa. De tempos em tempos ronca (aviso), explode
## jogando bombas de lava e solta rios de lava morro abaixo: a lava fecha os
## caminhos por um tempo, queima as árvores e machuca quem estiver em cima. Ao
## esfriar, a ponta de cada rio vira uma mina rica (temporária).
## Os rios saem aos pares, espelhados pelo centro: o mesmo para os dois lados.
## Tudo pelo partida.rng, no passo da simulação (igual nas máquinas da rede).

const PRIMEIRA := 150.0
const INTERVALO := Vector2(120.0, 170.0)
const AVISO := 10.0
const PASSO_RIO := 0.3           # segundos por célula que a lava avança
const DURACAO_LAVA := 45.0       # depois do rio parar, quanto tempo a lava fica acesa
const DANO_LAVA := 45.0          # em quem estiver na célula quando a lava chega
const DANO_BOMBA := 70.0
const OURO_MINA := 3200
const VIDA_MINA := 300.0

var partida: Partida
var centro: Vector3
var _t := PRIMEIRA
var _aviso := false
var _rios: Array = []            # [{"celulas": Array[Vector2i], "i": int, "t": float}]
var _lava: Array = []            # [{"celulas": Array, "niveis": Array, "t": float, "fim": Vector2i}]
var _bombas: Array = []          # [{"pos": Vector3, "t": float, "anel": MeshInstance3D}]
var _minas: Array = []           # [Mina, segundos restantes]
var _luz: OmniLight3D
var _t_fumaca := 0.0
var erupcoes := 0


func _init(p: Partida) -> void:
	partida = p
	var m := p.mapa
	var cc := Vector2i(m.largura / 2, m.altura / 2)
	centro = Vector3(cc.x, Mapa.topo_celula(cc), cc.y)
	_luz = OmniLight3D.new()
	_luz.light_color = Color("#ff7a2a")
	_luz.omni_range = 16.0
	_luz.light_energy = 2.2
	_luz.shadow_enabled = false
	p.mundo.add_child(_luz)
	_luz.global_position = centro + Vector3(0, 2.0, 0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--erupcao="):
			_t = float(a.split("=")[1])


func processar(dt: float) -> void:
	# visual: a cratera pulsa e solta fumaça (randf só no visual)
	_luz.light_energy = lerpf(_luz.light_energy, (5.5 if _aviso else 2.2) + sin(partida.tempo * 3.1) * 0.5, 0.1)
	_t_fumaca -= dt
	if _t_fumaca <= 0.0:
		_t_fumaca = 0.35 if _aviso else 0.9
		_fumaca()
	if partida.terminou:
		return
	_t -= dt
	if not _aviso and _t <= AVISO:
		_aviso = true
		_avisar("O vulcão está roncando! Erupção em %d s: saia de perto." % int(AVISO), Color("#ff8a4a"))
		partida.tocar_som("vulcao_ronco", centro, 2.0)
		partida.tremer(centro, 0.25)
	if _t <= 0.0:
		_aviso = false
		_t = partida.rng.randf_range(INTERVALO.x, INTERVALO.y)
		_erupcao()
	_passo_bombas(dt)
	_passo_rios(dt)
	_passo_lava(dt)
	_passo_minas(dt)


func _avisar(txt: String, cor: Color) -> void:
	for j in partida.jogadores:
		if j.humano:
			j.avisar(txt, cor, centro)


func _fumaca() -> void:
	if not partida.visivel_para_humanos(centro):
		return
	var p := Efeitos._particulas(partida.mundo, centro + Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)),
		Color("#3a3432") if randf() > 0.3 else Color("#5a4a44"), 6 if not _aviso else 12, 1.6, 3.2, 0.6, 3.2)
	p.spread = 18.0
	p.explosiveness = 0.2
	if randf() > 0.6:
		Efeitos._particulas(partida.mundo, centro + Vector3(0, 0.4, 0), Color("#ffb03a"), 4, 3.0, 0.8, -6.0, 0.6)


# --- Erupção ------------------------------------------------------------------------------

func _erupcao() -> void:
	erupcoes += 1
	print("vulcão: erupção %d (t=%.0f)" % [erupcoes, partida.tempo])
	partida.tocar_som("vulcao_erupcao", centro, 6.0)
	partida.tremer(centro, 0.9)
	Efeitos.explosao(partida, centro + Vector3(0, 1.0, 0), 3.5, Color("#ff7a2a"))
	Efeitos._particulas(partida.mundo, centro + Vector3(0, 1.0, 0), Color("#ffb03a"), 60, 12.0, 1.8, -9.0, 1.4)
	Efeitos._particulas(partida.mundo, centro + Vector3(0, 1.5, 0), Color("#2a2422"), 40, 5.0, 4.0, 0.5, 4.0)
	var m := partida.mapa
	var cc := Vector2i(m.largura / 2, m.altura / 2)
	# rios: 1 par (2 pares a partir da 3ª erupção), espelhados pelo centro
	var pares := 1 if erupcoes < 3 else 2
	var ang0 := partida.rng.randf() * TAU
	for k in pares:
		var ang := ang0 + k * PI * 0.5 + partida.rng.randf_range(-0.3, 0.3)
		var comp := partida.rng.randi_range(9, 15)
		var rio := _tracar(cc, ang, comp)
		_rios.append({"celulas": rio, "i": 0, "t": 0.0})
		var espelho: Array = []
		for c: Vector2i in rio:
			espelho.append(Vector2i(m.largura - 1 - c.x, m.altura - 1 - c.y))
		_rios.append({"celulas": espelho, "i": 0, "t": 0.0})
	# bombas de lava: caem uns segundos depois, também aos pares
	for k in 4:
		var ang := partida.rng.randf() * TAU
		var r := partida.rng.randf_range(7.0, 15.0)
		var c := cc + Vector2i(roundi(cos(ang) * r), roundi(sin(ang) * r))
		for alvo: Vector2i in [c, Vector2i(m.largura - 1 - c.x, m.altura - 1 - c.y)]:
			var pos := Mapa.centro_celula(alvo)
			var anel := Efeitos.criar_anel(3.0, Color("#ff6a2a"), 0.7, 1)
			partida.mundo.add_child(anel)
			anel.global_position = pos + Vector3(0, 0.08, 0)
			_bombas.append({"pos": pos, "t": 1.6 + k * 0.45, "anel": anel})
	_avisar("ERUPÇÃO! A lava fecha caminhos por um tempo; quando esfriar, deixa minas ricas.", Color("#ff6a2a"))


## Caminho do rio: sai do pé do cone e desce serpenteando.
func _tracar(cc: Vector2i, ang: float, comp: int) -> Array:
	var cel: Array = []
	var p := Vector2(cc) + Vector2(0.5, 0.5) + Vector2(cos(ang), sin(ang)) * 6.2
	var dir := ang
	for k in comp:
		var c := Vector2i(floori(p.x), floori(p.y))
		if not cel.has(c):
			cel.append(c)
		# alarga às vezes para o lado
		if partida.rng.randf() < 0.45:
			var lado := Vector2(-sin(dir), cos(dir)) * (1.0 if partida.rng.randf() < 0.5 else -1.0)
			var c2 := Vector2i(floori(p.x + lado.x), floori(p.y + lado.y))
			if not cel.has(c2):
				cel.append(c2)
		dir += partida.rng.randf_range(-0.45, 0.45)
		p += Vector2(cos(dir), sin(dir))
	return cel


func _passo_bombas(dt: float) -> void:
	for b: Dictionary in _bombas.duplicate():
		b["t"] = float(b["t"]) - dt
		if float(b["t"]) > 0.0:
			continue
		_bombas.erase(b)
		var anel: MeshInstance3D = b["anel"]
		if is_instance_valid(anel):
			anel.queue_free()
		var pos: Vector3 = b["pos"]
		Efeitos.raio(partida, centro + Vector3(0, 3, 0), pos, Color("#ff9a3a"), 0.25)
		Efeitos.explosao(partida, pos + Vector3(0, 0.3, 0), 1.5, Color("#ff7a2a"))
		partida.tocar_som("lava_bomba", pos, -2.0)
		for e: Entidade in partida._entidades_em(pos, 1.6):
			if not e.vivo or e.distancia_borda(pos) > 1.5 or e.time < 0:
				continue
			if e is Unidade and (e as Unidade).guarnicao != null:
				continue
			e.receber_dano(DANO_BOMBA if e is Unidade else DANO_BOMBA * 1.5, "magico", null)


func _passo_rios(dt: float) -> void:
	var m := partida.mapa
	var novas: Array = []
	for r: Dictionary in _rios.duplicate():
		r["t"] = float(r["t"]) - dt
		if float(r["t"]) > 0.0:
			continue
		r["t"] = PASSO_RIO
		var cels: Array = r["celulas"]
		var i: int = r["i"]
		if i >= cels.size():
			_rios.erase(r)
			continue
		r["i"] = i + 1
		var c: Vector2i = cels[i]
		if not m.dentro(c):
			r["i"] = cels.size()
			continue
		var t := m.tipo_terreno(c)
		if t == Mapa.Terreno.AGUA:
			# vapor: a lava para na água
			Efeitos._particulas(partida.mundo, Mapa.centro_celula(c) + Vector3(0, 0.3, 0), Color("#e8e8e8"), 18, 2.0, 1.4, 0.8, 1.6)
			partida.tocar_som("lava_vapor", Mapa.centro_celula(c), -6.0)
			r["i"] = cels.size()
			continue
		if t != Mapa.Terreno.GRAMA and t != Mapa.Terreno.ARVORE:
			continue  # rocha, rampa, ponte, abismo, lava: passa por cima sem mudar
		var e = m.ocupante.get(c)
		if e != null and is_instance_valid(e):
			# muros e prédios seguram a lava (e queimam)
			if e is Entidade and (e as Entidade).vivo:
				(e as Entidade).receber_dano(120.0, "magico", null)
				Efeitos.explosao(partida, Mapa.centro_celula(c) + Vector3(0, 0.4, 0), 0.8, Color("#ff7a2a"))
			r["i"] = cels.size()
			continue
		novas.append([c, i == cels.size() - 1 or r["i"] >= cels.size(), r])
	if novas.is_empty():
		return
	var mudancas: Array = []
	for n: Array in novas:
		var c: Vector2i = n[0]
		var idx := c.y * m.largura + c.x
		var reg := _registro_do_rio(n[2])
		(reg["celulas"] as Array).append(c)
		(reg["niveis"] as Array).append(m.nivel[idx])
		reg["fim"] = c
		mudancas.append([c, Mapa.Terreno.LAVA, m.nivel[idx], false])
	m.alterar_terreno(mudancas)
	for mu: Array in mudancas:
		var c: Vector2i = mu[0]
		var pos := Mapa.centro_celula(c)
		if randf() < 0.5:
			Efeitos._particulas(partida.mundo, pos + Vector3(0, 0.2, 0), Color("#ff9a2a"), 6, 2.0, 0.6, -6.0, 0.5)
		for e: Entidade in partida._entidades_em(pos, 1.2):
			if e is Unidade and e.vivo and not (e as Unidade).voa and Mapa.celula_de(e.global_position) == c:
				var u := e as Unidade
				u.receber_dano(DANO_LAVA, "magico", null)
				if u.vivo:
					# pula para fora da lava
					var livre := m.livre_mais_proxima(c, u.time, 6)
					var destino := Mapa.centro_celula(livre)
					u.global_position = Vector3(destino.x, Mapa.altura_celula(livre), destino.z)
					u.parar()
	partida.tocar_som("lava_corre", Mapa.centro_celula(mudancas[0][0]), -10.0)


## Cada rio guarda as células que virou lava (para esfriar depois).
func _registro_do_rio(r: Dictionary) -> Dictionary:
	if not r.has("registro"):
		var reg := {"celulas": [], "niveis": [], "t": DURACAO_LAVA, "fim": Vector2i(-1, -1), "rio": r}
		r["registro"] = reg
		_lava.append(reg)
	return r["registro"]


func _passo_lava(dt: float) -> void:
	for reg: Dictionary in _lava.duplicate():
		if _rios.has(reg["rio"]):
			continue  # ainda descendo
		reg["t"] = float(reg["t"]) - dt
		if float(reg["t"]) > 0.0:
			continue
		_lava.erase(reg)
		_esfriar(reg)


func _esfriar(reg: Dictionary) -> void:
	var m := partida.mapa
	var cels: Array = reg["celulas"]
	if cels.is_empty():
		return
	print("vulcão: esfriou um rio de %d células (fim %s)" % [cels.size(), str(reg["fim"])])
	var mudancas: Array = []
	for k in cels.size():
		var c: Vector2i = cels[k]
		if m.tipo_terreno(c) == Mapa.Terreno.LAVA:
			mudancas.append([c, Mapa.Terreno.GRAMA, reg["niveis"][k], true])
			Efeitos._particulas(partida.mundo, Mapa.centro_celula(c) + Vector3(0, 0.2, 0), Color("#8a8580"), 5, 1.2, 1.6, 0.5, 1.2)
	m.alterar_terreno(mudancas)
	partida.tocar_som("lava_vapor", Mapa.centro_celula(cels[cels.size() / 2]), -4.0)
	# mina rica na ponta (o rio de pedra fundida trouxe ouro de baixo)
	var fim: Vector2i = reg["fim"]
	for tentativa in [fim, cels[maxi(0, cels.size() - 3)], cels[cels.size() / 2]]:
		var c: Vector2i = (tentativa as Vector2i) - Vector2i.ONE
		if m.area_livre(c, Mina.TAM):
			var mina := partida.criar_mina(tentativa, OURO_MINA, true)
			_minas.append([mina, VIDA_MINA])
			Efeitos.brilho_cura(partida, mina.global_position, Color("#ffd23f"))
			_avisar("A lava esfriou e deixou uma mina rica de %d de ouro!" % OURO_MINA, Color("#ffd870"))
			print("vulcão: mina rica em ", tentativa, " (t=%.0f)" % partida.tempo)
			break


func _passo_minas(dt: float) -> void:
	for par: Array in _minas.duplicate():
		var mi: Mina = par[0]
		if not is_instance_valid(mi):
			_minas.erase(par)
			continue
		par[1] = float(par[1]) - dt
		if float(par[1]) <= 0.0 or mi.ouro <= 0:
			_minas.erase(par)
			Efeitos.poeira(partida, mi.global_position, 2.0)
			partida.remover_mina(mi)
