class_name Ambiente
extends Node
## Ciclo de dia e noite e o clima (chuva, neve, tempestade). A parte que mexe
## no jogo (visão, velocidade, dano, raios) segue o tempo da partida e o
## partida.rng, então é igual em todas as máquinas; o resto é só visual.

const CICLO := 480.0         # segundos para um dia inteiro
const INICIO := 0.08         # começa de manhã
const VISAO_NOITE := 0.65

## Estações: cada uma dura ESTACAO segundos, em ciclo. No inverno dos biomas
## frios a água congela: rios e fossos viram caminho e os barcos param.
const ESTACAO := 150.0
const ESTACOES := ["primavera", "verao", "outono", "inverno"]
const INFO_ESTACOES := {
	"primavera": {"nome": "Primavera", "cor": Color("#9ae87a"),
		"aviso": "Primavera: chove mais e as crianças nascem mais rápido nas casas."},
	"verao": {"nome": "Verão", "cor": Color("#ffd25a"),
		"aviso": "Verão: tempestades mais frequentes, sem neve."},
	"outono": {"nome": "Outono", "cor": Color("#ff9a4a"),
		"aviso": "Outono, tempo de colheita: os coletores trazem 15% mais ouro."},
	"inverno": {"nome": "Inverno", "cor": Color("#a8d8ff"),
		"aviso": "Inverno: neva mais. Logo os rios e fossos vão congelar e dar passagem."},
}
## Chances de cada clima quando o tempo está limpo, por estação [chuva, neve, tempestade].
const CHANCES_CLIMA := {
	"primavera": [0.45, 0.05, 0.12], "verao": [0.2, 0.0, 0.3],
	"outono": [0.35, 0.1, 0.15], "inverno": [0.1, 0.55, 0.08],
}

## Clima: efeito no jogo e nome para o aviso.
const CLIMAS := {
	"limpo": {"nome": "Tempo limpo", "aviso": "O tempo abriu."},
	"chuva": {"nome": "Chuva", "aviso": "Começou a chover: flechas e virotes causam 25% menos dano."},
	"neve": {"nome": "Neve", "aviso": "Está nevando: todas as tropas andam 15% mais devagar."},
	"tempestade": {"nome": "Tempestade", "aviso": "Tempestade! Raios caem no campo e as flechas perdem força."},
}

var partida: Partida
var env: Environment
var sol: DirectionalLight3D
var clima := "limpo"
var noite := false
var _t_clima := 0.0
var _t_raio := 0.0
var _flash := 0.0
var _particulas: Array = []   # [GPUParticles3D, AreaJogador]
var _luzes: Dictionary = {}    # Estrutura -> OmniLight3D
var _t_luzes := 0.0
var _clima_visual := ""
var _bioma := "verde"
var _cor_fundo: Color
var _cor_neblina: Color
var _cor_ambiente: Color
var _inicio := INICIO
var estacao := "primavera"
var _desloc_estacao := 0.0
var _avisou_degelo := false
var _gelo := 0.0
var _gelo_base := 0.0
var _neve := 0.0
var _outono := 0.0
var _molhado := 0.0


func configurar(p: Partida, e: Environment, s: DirectionalLight3D, bioma: String) -> void:
	partida = p
	env = e
	sol = s
	_bioma = bioma
	_cor_fundo = e.background_color
	_cor_neblina = e.fog_light_color
	_cor_ambiente = e.ambient_light_color
	_t_clima = 140.0 + partida.rng.randf() * 80.0
	_gelo_base = 1.0 if bioma == "neve" else 0.0
	_gelo = _gelo_base
	# testes: --hora=0.75 (0 amanhecer, 0.8 noite), --clima=chuva|neve|tempestade
	# e --estacao=inverno (começa nela; --estacao=inverno+ já com o gelo)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hora="):
			_inicio = float(a.split("=")[1])
		elif a.begins_with("--clima="):
			clima = a.split("=")[1]
			_t_clima = 9999.0
		elif a.begins_with("--estacao="):
			var nome := a.split("=")[1]
			_desloc_estacao = maxf(0, ESTACOES.find(nome.trim_suffix("+"))) * ESTACAO + (20.0 if nome.ends_with("+") else 0.0)
	estacao = ESTACOES[indice_estacao()]
	RenderingServer.global_shader_parameter_set("neve_chao", 0.0)
	RenderingServer.global_shader_parameter_set("tinta_outono", 0.0)
	RenderingServer.global_shader_parameter_set("molhado", 0.0)


func indice_estacao() -> int:
	return int((partida.tempo + _desloc_estacao) / ESTACAO) % ESTACOES.size()


## Segundos desde o começo da estação atual.
func tempo_na_estacao() -> float:
	return fposmod(partida.tempo + _desloc_estacao, ESTACAO)


func nome_estacao() -> String:
	return INFO_ESTACOES[estacao]["nome"]


func frio() -> bool:
	return _bioma not in ["deserto", "tropical", "cinzas"]


## Outono: a colheita rende mais.
func mult_coleta() -> float:
	return 1.15 if estacao == "outono" else 1.0


## 0..1 dentro do dia (0 = amanhecer).
func hora() -> float:
	return fposmod(_inicio + partida.tempo / CICLO, 1.0)


## 1 = dia claro, 0 = noite fechada.
func luz() -> float:
	var h := hora()
	if h < 0.55:
		return 1.0
	if h < 0.65:
		return 1.0 - (h - 0.55) / 0.1
	if h < 0.92:
		return 0.0
	return (h - 0.92) / 0.08


func mult_visao() -> float:
	return lerpf(VISAO_NOITE, 1.0, luz())


func mult_vel() -> float:
	return 0.85 if clima == "neve" else 1.0


func mult_dano(tipo: String) -> float:
	if tipo == "perfurante" and clima in ["chuva", "tempestade"]:
		return 0.75
	return 1.0


func texto_hora() -> String:
	var h := hora()
	if h < 0.05 or h >= 0.92:
		return "Amanhecer"
	if h < 0.55:
		return "Dia"
	if h < 0.65:
		return "Anoitecer"
	return "Noite"


# --- Passo (lógica) ----------------------------------------------------------------

func processar(delta: float) -> void:
	_estacoes()
	var era_noite := noite
	noite = luz() < 0.35
	if noite != era_noite:
		_avisar("A noite caiu: a visão de todos diminui. As torres acendem tochas." if noite else "Amanheceu.",
			Color("#9fb4ff") if noite else Color("#ffe9a0"))
	_t_clima -= delta
	if _t_clima <= 0.0:
		_t_clima = 150.0 + partida.rng.randf() * 110.0
		_trocar_clima()
	if clima == "tempestade":
		_t_raio -= delta
		if _t_raio <= 0.0:
			_t_raio = 3.5 + partida.rng.randf() * 5.0
			_cair_raio()
	_visual(delta)


func _estacoes() -> void:
	var nova: String = ESTACOES[indice_estacao()]
	if nova != estacao:
		estacao = nova
		_avisou_degelo = false
		_avisar(INFO_ESTACOES[estacao]["aviso"], INFO_ESTACOES[estacao]["cor"])
		_t_clima = minf(_t_clima, 12.0 + partida.rng.randf() * 20.0)  # o tempo muda logo
	if not frio():
		return
	var t := tempo_na_estacao()
	if estacao == "inverno" and not partida.mapa.congelado and t >= 15.0:
		partida.mapa.congelar(true)
		_avisar("O gelo fechou os rios e fossos: dá para atravessar a pé! Barcos ficam presos.", Color("#bfe6ff"))
	elif estacao == "inverno" and partida.mapa.congelado and t >= ESTACAO - 15.0 and not _avisou_degelo:
		_avisou_degelo = true
		_avisar("O gelo está rachando! Saiam de cima dos rios.", Color("#ffb08a"))
	elif estacao != "inverno" and partida.mapa.congelado:
		var no_gelo: Array = []
		for u: Unidade in partida.unidades:
			if u.vivo and not u.voa and not u.barco and partida.mapa.eh_gelo(Mapa.celula_de(u.global_position)):
				no_gelo.append(u)
		partida.mapa.congelar(false)
		for u: Unidade in no_gelo:
			u.receber_dano(u.hp_max * 0.25, "magico", null)
		_avisar("O gelo derreteu: a água voltou." + (" %d tropas caíram na água gelada!" % no_gelo.size() if not no_gelo.is_empty() else ""), Color("#a8e0ff"))


func _trocar_clima() -> void:
	var r := partida.rng.randf()
	var novo := "limpo"
	if clima == "limpo":
		var ch: Array = CHANCES_CLIMA[estacao]
		if r < ch[0]:
			novo = "chuva"
		elif r < ch[0] + ch[1]:
			novo = "neve"
		elif r < ch[0] + ch[1] + ch[2]:
			novo = "tempestade"
	# sem neve no deserto e nos trópicos: vira chuva
	if novo == "neve" and _bioma in ["deserto", "tropical", "cinzas"]:
		novo = "chuva"
	if novo == clima:
		return
	clima = novo
	_avisar(CLIMAS[clima]["aviso"], Color("#a8e0ff"))


## Raio da tempestade: cai perto de alguma tropa (de qualquer lado) e fere quem estiver lá.
func _cair_raio() -> void:
	if partida.unidades.is_empty():
		return
	var u: Unidade = partida.unidades[partida.rng.randi() % partida.unidades.size()]
	if not is_instance_valid(u) or not u.vivo:
		return
	var p := u.global_position + Vector3(partida.rng.randf_range(-3, 3), 0, partida.rng.randf_range(-3, 3))
	p.y = Mapa.altura_em(p)
	for e: Entidade in partida._entidades_em(p, 1.6):
		if e.vivo and e is Unidade and e.distancia_borda(p) <= 1.6:
			e.receber_dano(45.0, "magico", null)
	Efeitos.raio(partida, p + Vector3(0.8, 22, -0.6), p, Color("#e8f4ff"), 0.22)
	Efeitos.explosao(partida, p + Vector3(0, 0.2, 0), 1.4, Color("#cfe6ff"))
	partida.tocar_som("explosao_bolsa", p, 2.0)
	_flash = 1.0


func _avisar(txt: String, cor: Color) -> void:
	for j in partida.jogadores:
		if j.humano:
			j.avisar(txt, cor)


# --- Visual ------------------------------------------------------------------------

func _visual(delta: float) -> void:
	var l := luz()
	var tempo_ruim := 0.0
	match clima:
		"chuva": tempo_ruim = 0.35
		"neve": tempo_ruim = 0.15
		"tempestade": tempo_ruim = 0.6
	_flash = maxf(0.0, _flash - delta * 4.0)
	# sol: gira devagar, fica laranja no fim da tarde e vira "lua" azulada à noite
	var h := hora()
	sol.rotation_degrees = Vector3(lerpf(-62.0, -28.0, absf(h - 0.3) / 0.7), -34.0 + h * 60.0, 0)
	var cor_dia := Color("#fff4e0")
	var cor_tarde := Color("#ffb070")
	var cor_noite := Color("#8aa4ff")
	var c := cor_dia
	if h > 0.45 and h < 0.65:
		c = cor_dia.lerp(cor_tarde, clampf((h - 0.45) / 0.12, 0.0, 1.0))
	if l < 1.0 and h >= 0.55:
		c = c.lerp(cor_noite, 1.0 - l)
	elif h >= 0.92:
		c = cor_noite.lerp(cor_tarde, l)
	sol.light_color = c
	sol.light_energy = lerpf(0.32, 1.25, l) * (1.0 - tempo_ruim * 0.45) + _flash * 1.6
	env.ambient_light_energy = lerpf(0.3, 0.55, l) * (1.0 - tempo_ruim * 0.3) + _flash * 0.5
	env.ambient_light_color = _cor_ambiente.lerp(Color("#5a6a9a"), 1.0 - l)
	env.background_color = _cor_fundo.lerp(Color("#0c1220"), 1.0 - l).lerp(Color("#3a4450"), tempo_ruim * 0.5)
	env.fog_light_color = _cor_neblina.lerp(Color("#2a3450"), 1.0 - l).lerp(Color("#7a8490"), tempo_ruim * 0.5)
	env.adjustment_saturation = 1.05 - tempo_ruim * 0.25
	if _clima_visual != clima:
		_clima_visual = clima
		_refazer_particulas()
	# estações: neve acumulando, folhas de outono, chão molhado e o gelo da água
	var alvo_neve := 0.0
	if clima == "neve":
		alvo_neve = 0.8
	elif estacao == "inverno" and frio():
		alvo_neve = 0.45
	_neve = move_toward(_neve, alvo_neve, delta * (0.02 if alvo_neve > _neve else 0.012))
	_outono = move_toward(_outono, 0.75 if estacao == "outono" else 0.0, delta * 0.02)
	_molhado = move_toward(_molhado, 1.0 if clima in ["chuva", "tempestade"] else 0.0, delta * (0.08 if clima != "limpo" else 0.03))
	RenderingServer.global_shader_parameter_set("neve_chao", _neve)
	RenderingServer.global_shader_parameter_set("tinta_outono", _outono)
	RenderingServer.global_shader_parameter_set("molhado", _molhado)
	var alvo_gelo := 1.0 if partida.mapa.congelado else _gelo_base
	if absf(_gelo - alvo_gelo) > 0.001:
		_gelo = move_toward(_gelo, alvo_gelo, delta * 0.25)
		if partida.mapa._mat_agua:
			partida.mapa._mat_agua.set_shader_parameter("gelo", _gelo)
	for par: Array in _particulas:
		var gp: GPUParticles3D = par[0]
		var a: AreaJogador = par[1]
		if is_instance_valid(a) and is_instance_valid(gp):
			var f := a.foco_mundo()
			gp.global_position = Vector3(f.x, f.y + 16.0, f.z)
			var k := clampf(a.zoom / 30.0, 0.6, 2.6)
			(gp.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(22.0 * k, 1.0, 16.0 * k)
	_t_luzes -= delta
	if _t_luzes <= 0.0:
		_t_luzes = 1.0
		_atualizar_luzes()


func _refazer_particulas() -> void:
	for par: Array in _particulas:
		if is_instance_valid(par[0]):
			(par[0] as Node).queue_free()
	_particulas.clear()
	if clima == "limpo":
		return
	for a: AreaJogador in partida.areas:
		var gp := GPUParticles3D.new()
		var neve := clima == "neve"
		gp.amount = 900 if neve else (2200 if clima == "tempestade" else 1500)
		gp.lifetime = 4.5 if neve else 1.3
		gp.preprocess = gp.lifetime
		gp.visibility_aabb = AABB(Vector3(-80, -40, -80), Vector3(160, 60, 160))
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.layers = Partida.camada_privada(a.jogador.idx) if a.jogador else 1
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(22, 1, 16)
		pm.direction = Vector3(0.15, -1, 0.05)
		pm.spread = 4.0 if not neve else 25.0
		pm.initial_velocity_min = 18.0 if not neve else 2.5
		pm.initial_velocity_max = 24.0 if not neve else 4.0
		pm.gravity = Vector3(0, -9.0, 0) if not neve else Vector3(0.4, -0.6, 0.2)
		if neve:
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.6
		gp.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.03, 0.55) if not neve else Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.75, 0.82, 0.95, 0.45) if not neve else Color(1, 1, 1, 0.9)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if not neve else BaseMaterial3D.BILLBOARD_ENABLED
		q.material = m
		gp.draw_pass_1 = q
		partida.mundo.add_child(gp)
		_particulas.append([gp, a])


## Tochas nas torres e na fortaleza durante a noite (sem sombra, alcance curto).
func _atualizar_luzes() -> void:
	var acesas := luz() < 0.6
	for e in _luzes.keys():
		if not is_instance_valid(e) or not (e as Estrutura).vivo:
			if is_instance_valid(_luzes[e]):
				(_luzes[e] as Node).queue_free()
			_luzes.erase(e)
	if not acesas:
		for e in _luzes.keys():
			(_luzes[e] as Node).queue_free()
		_luzes.clear()
		return
	var energia := clampf((0.6 - luz()) / 0.4, 0.0, 1.0) * 1.6
	for e: Estrutura in partida.estruturas:
		if not e.construida or not (e.info["categoria"] == "torre" or e.tipo == "fortaleza" or e.tipo == "casa"):
			continue
		var luz_no: OmniLight3D = _luzes.get(e)
		if luz_no == null:
			luz_no = OmniLight3D.new()
			luz_no.light_color = Color("#ffb060")
			luz_no.omni_range = 7.0 if e.tipo == "fortaleza" else 4.5
			luz_no.shadow_enabled = false
			luz_no.position = Vector3(0, 2.2 if e.tipo != "casa" else 1.2, 0)
			e.add_child(luz_no)
			_luzes[e] = luz_no
		luz_no.light_energy = energia
