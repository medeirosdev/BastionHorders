class_name Habilidades
extends RefCounted
## Habilidades de herói e poderes de facção. Tudo que dura (dano contínuo,
## explosão com atraso, chuva de meteoros) vira um registro em
## partida.efeitos_ativos, atualizado no passo da partida — nada depende de
## timers soltos, então o resultado é o mesmo em todas as máquinas (rede).


## O herói `u` usa a habilidade i (0..2) mirando em `ponto`. "" = deu certo.
static func usar(p: Partida, u: Unidade, i: int, ponto: Vector3) -> String:
	if u == null or not is_instance_valid(u) or not u.vivo or not u.heroi:
		return "Selecione o herói"
	var lista: Array = u.info.get("habilidades", [])
	if i < 0 or i >= lista.size():
		return ""
	if u.recargas_hab[i] > 0.0:
		return "Recarregando (%ds)" % ceili(u.recargas_hab[i])
	var h: Dictionary = Dados.HABILIDADES[lista[i]]
	if h.get("alvo", "") == "ponto":
		var alc: float = h.get("alcance", 8.0)
		var d := Vector2(ponto.x - u.global_position.x, ponto.z - u.global_position.z)
		if d.length() > alc:
			ponto = u.global_position + Vector3(d.x, 0, d.y).normalized() * alc
	else:
		ponto = u.global_position
	u.recargas_hab[i] = float(h["recarga"])
	u.rig.tocar(RigVoxel.Estado.MAGIA)
	aplicar(p, u.jogador, u, h["efeito"], ponto, u.poder_hab())
	return ""


## Poder global da facção do jogador.
static func poder(p: Partida, j: Jogador, ponto: Vector3) -> String:
	var pw: Dictionary = Dados.PODERES.get(j.faccao, {})
	if pw.is_empty():
		return ""
	if j.t_poder > 0.0:
		return "Poder recarregando (%ds)" % ceili(j.t_poder)
	j.t_poder = float(pw["recarga"])
	aplicar(p, j, null, pw["efeito"], ponto, 1.0)
	for o in p.jogadores:
		if o.humano:
			if o.time == j.time:
				o.avisar("%s: %s!" % [j.nome, pw["nome"]], Color("#ffd870"))
			else:
				o.avisar("O inimigo usou %s!" % pw["nome"], Color("#ff7a5a"))
	return ""


static func aplicar(p: Partida, j: Jogador, u: Unidade, ef: Dictionary, ponto: Vector3, mult: float) -> void:
	var t := j.time
	var cor: Color = ef.get("cor", Color("#ffd870"))
	ponto.y = Mapa.altura_em(ponto)
	match ef["tipo"]:
		"area":
			var reg := {"tipo": "area", "ef": ef, "ponto": ponto, "time": t, "j": j, "atk": u, "mult": mult,
				"t": float(ef.get("atraso", 0.0))}
			if reg["t"] > 0.0:
				reg["anel"] = _anel(p, ponto, float(ef["raio"]), cor, 0.35)
			p.efeitos_ativos.append(reg)
			if reg["t"] <= 0.0:
				_explodir(p, reg)
				p.efeitos_ativos.erase(reg)
		"dot":
			p.efeitos_ativos.append({"tipo": "dot", "ef": ef, "ponto": ponto, "time": t, "j": j, "atk": u, "mult": mult,
				"t": float(ef["duracao"]), "tick": 0.0, "anel": _anel(p, ponto, float(ef["raio"]), cor, 0.45)})
		"chuva":
			p.efeitos_ativos.append({"tipo": "chuva", "ef": ef, "ponto": ponto, "time": t, "j": j, "atk": u, "mult": mult,
				"t": float(ef["duracao"]), "restam": int(ef["n"]), "prox": 0.0, "anel": _anel(p, ponto, float(ef["raio"]), cor, 0.3)})
		"buff":
			for a: Unidade in p.aliados_em(ponto, float(ef["raio"]), t):
				a.aplicar_bonus(ef["buff"], float(ef["valor"]) * mult, float(ef["duracao"]))
				if ef.has("furia"):
					a.aplicar_bonus("furia", float(ef["furia"]) * mult, float(ef["duracao"]))
				Efeitos.brilho_cura(p, a.global_position, cor)
			p.tocar_som("magia", ponto, -4.0)
		"cura":
			for a: Unidade in p.aliados_em(ponto, float(ef["raio"]), t):
				a.curar(float(ef["valor"]) * mult)
				Efeitos.brilho_cura(p, a.global_position, Color("#6aff9a"))
		"dreno":
			var total := 0.0
			for e: Entidade in p.inimigos_em(ponto, float(ef["raio"]), t):
				if e.eh_estrutura:
					continue
				total += p.causar_dano(u, e, float(ef["dano"]) * mult, "magico", 0.0, e.global_position)
				Efeitos.raio(p, e.centro(), u.centro() if u else ponto, Color("#c070ff"), 0.25)
			if u:
				u.curar(total)
		"invocar":
			var n := int(ef["n"])
			for k in n:
				var ang := TAU * k / n
				var pos := ponto + Vector3(cos(ang), 0, sin(ang)) * 1.3
				var c := p.mapa.livre_mais_proxima(Mapa.celula_de(pos), t)
				var nova := p.criar_unidade(ef["unidade"], j, Mapa.centro_celula(c))
				nova.vida_util = float(ef.get("vida_util", 30.0))
				nova.mandar_atacar_mover(ponto)
				nova.set_meta("invocado", true)  # não ocupa população
				Efeitos.brilho_cura(p, nova.global_position, cor)
			p.tocar_som("magia", ponto, -2.0)
		"teleporte":
			if u:
				var c := p.mapa.livre_mais_proxima(Mapa.celula_de(ponto), t)
				Efeitos.brilho_cura(p, u.global_position, Color("#8fe3ff"))
				u.global_position = Mapa.centro_celula(c)
				u.parar()
				Efeitos.brilho_cura(p, u.global_position, Color("#8fe3ff"))
				if p.nevoa:
					p.nevoa.aplicar(u)
		"investida":
			if u:
				u.comecar_dash(ponto, ef)
		"saque":
			if u:
				var melhor: Entidade = null
				for e: Entidade in p.inimigos_em(u.global_position, float(ef["raio"]), t):
					if e.eh_estrutura and (melhor == null or e.global_position.distance_to(u.global_position) < melhor.global_position.distance_to(u.global_position)):
						melhor = e
				if melhor:
					var d := p.causar_dano(u, melhor, float(ef["dano"]) * mult, "cerco", 0.0, melhor.global_position)
					var ouro := int(d * 0.3)
					j.receber_ouro(ouro)
					Efeitos.explosao(p, melhor.global_position + Vector3(0, 0.5, 0), 1.2, Color("#ffd23f"))
					if j.humano:
						j.avisar("Saque: +%d de ouro" % ouro, Color("#ffd870"))


## Avança os efeitos que duram. Chamado pela partida a cada passo.
static func processar(p: Partida, delta: float) -> void:
	var fim: Array = []
	for reg: Dictionary in p.efeitos_ativos:
		reg["t"] -= delta
		var ef: Dictionary = reg["ef"]
		match reg["tipo"]:
			"area":
				if reg["t"] <= 0.0:
					_explodir(p, reg)
					fim.append(reg)
			"dot":
				reg["tick"] -= delta
				if reg["tick"] <= 0.0:
					reg["tick"] = 0.5
					var atk: Entidade = reg["atk"] if reg["atk"] != null and is_instance_valid(reg["atk"]) else null
					for e: Entidade in p.inimigos_em(reg["ponto"], float(ef["raio"]), reg["time"]):
						if e.eh_estrutura and not ef.get("estruturas", false):
							continue
						p.causar_dano(atk, e, float(ef["dps"]) * 0.5 * float(reg["mult"]), ef["tipo_dano"], 0.0, e.global_position)
						if ef.has("lento"):
							e.aplicar_lento(float(ef["lento"]), 0.7)
					Efeitos.explosao(p, reg["ponto"] + Vector3(0, 0.2, 0), float(ef["raio"]) * 0.5, ef.get("cor", Color.WHITE))
				if reg["t"] <= 0.0:
					fim.append(reg)
			"chuva":
				reg["prox"] -= delta
				if reg["prox"] <= 0.0 and reg["restam"] > 0:
					reg["restam"] -= 1
					reg["prox"] = float(ef["duracao"]) / float(ef["n"])
					var r: float = ef["raio"]
					var ang := p.rng.randf() * TAU
					var dist := sqrt(p.rng.randf()) * r
					var alvo: Vector3 = reg["ponto"] + Vector3(cos(ang), 0, sin(ang)) * dist
					alvo.y = Mapa.altura_em(alvo)
					var atk2: Entidade = reg["atk"] if reg["atk"] != null and is_instance_valid(reg["atk"]) else null
					p.causar_dano_area(atk2, reg["time"], float(ef["dano"]) * float(reg["mult"]), ef["tipo_dano"], 1.6, alvo)
					if ef.has("lento"):
						for e2: Entidade in p.inimigos_em(alvo, 2.0, reg["time"]):
							if not e2.eh_estrutura:
								e2.aplicar_lento(float(ef["lento"]), 1.2)
					Efeitos.raio(p, alvo + Vector3(1.5, 14, -1.5), alvo, ef.get("cor", Color.WHITE), 0.25)
					Efeitos.explosao(p, alvo + Vector3(0, 0.3, 0), 1.6, ef.get("cor", Color.WHITE))
					p.tocar_som("explosao_bolsa", alvo, -4.0)
				if reg["t"] <= 0.0 and reg["restam"] <= 0:
					fim.append(reg)
	for reg: Dictionary in fim:
		p.efeitos_ativos.erase(reg)
		var anel = reg.get("anel")
		if anel != null and is_instance_valid(anel):
			anel.queue_free()


static func _explodir(p: Partida, reg: Dictionary) -> void:
	var ef: Dictionary = reg["ef"]
	var atk: Entidade = reg["atk"] if reg["atk"] != null and is_instance_valid(reg["atk"]) else null
	var pos: Vector3 = reg["ponto"]
	var r: float = ef["raio"]
	for e: Entidade in p.inimigos_em(pos, r, reg["time"]):
		if e is Unidade and (e as Unidade).guarnicao != null:
			continue
		p.causar_dano(atk, e, float(ef["dano"]) * float(reg["mult"]), ef["tipo_dano"], 0.0, e.global_position)
		if ef.has("lento") and not e.eh_estrutura:
			e.aplicar_lento(float(ef["lento"]), float(ef.get("duracao", 2.0)))
	if ef.has("cura"):
		for a: Unidade in p.aliados_em(pos, r, reg["time"]):
			a.curar(float(ef["cura"]))
	Efeitos.explosao(p, pos + Vector3(0, 0.3, 0), r, ef.get("cor", Color("#ffb02e")))
	p.tocar_som("explosao_bolsa", pos, -2.0)
	var anel = reg.get("anel")
	if anel != null and is_instance_valid(anel):
		anel.queue_free()
		reg.erase("anel")


static func _anel(p: Partida, pos: Vector3, r: float, cor: Color, alfa: float) -> MeshInstance3D:
	var a := Efeitos.criar_anel(r * 2.0, cor, alfa, 1)
	p.mundo.add_child(a)
	a.global_position = pos + Vector3(0, 0.08, 0)
	return a
