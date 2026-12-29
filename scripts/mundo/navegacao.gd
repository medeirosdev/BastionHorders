class_name Navegacao
extends RefCounted
## Caminhos na grade, um AStarGrid2D por time.
##
## Para o próprio time, as estruturas são sólidas (o portão e as estacas
## deixam passar). Para o inimigo, muros e prédios NÃO são sólidos: só custam
## caro. Assim, se o desvio for longo demais, o caminho atravessa o muro, e a
## unidade para na frente dele e o quebra.

const PESO_BARREIRA := 9.0
const PESO_ESTACAS := 3.0
const PESO_PREDIO := 30.0

var mapa: Mapa
var grades: Array[AStarGrid2D] = []
## Barcos: só a água aberta (inclusive sob pontes) é caminho.
var agua: AStarGrid2D


func _init(m: Mapa, n_times: int) -> void:
	mapa = m
	for t in n_times:
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, mapa.largura, mapa.altura)
		g.cell_size = Vector2.ONE
		g.offset = Vector2(0.5, 0.5)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		grades.append(g)
	agua = AStarGrid2D.new()
	agua.region = Rect2i(0, 0, mapa.largura, mapa.altura)
	agua.cell_size = Vector2.ONE
	agua.offset = Vector2(0.5, 0.5)
	agua.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	agua.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	agua.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	agua.update()
	for x in mapa.largura:
		for z in mapa.altura:
			atualizar(Vector2i(x, z))
	mapa.celula_mudou.connect(atualizar)


## Grade do time (a última serve aos neutros: acampamentos de monstros).
func grade(time: int) -> AStarGrid2D:
	return grades[clampi(time, 0, grades.size() - 1)]


func atualizar(c: Vector2i) -> void:
	if not mapa.dentro(c):
		return
	agua.set_point_solid(c, not mapa.navegavel(c))
	var livre := mapa.terreno_livre(c)
	var e = mapa.ocupante.get(c)
	var sobre_agua: bool = e != null and (e as Entidade).info.get("sobre_agua", false)
	for t in grades.size():
		var g := grades[t]
		if not livre and not sobre_agua:
			g.set_point_solid(c, true)
			continue
		if e == null:
			g.set_point_solid(c, false)
			g.set_point_weight_scale(c, 1.0)
			continue
		var ent := e as Entidade
		if sobre_agua:
			# ponte levadiça: abaixada todos passam; levantada é muro para o inimigo
			var passa := ent.passavel_para(t)
			g.set_point_solid(c, not passa and (ent.time == t or t >= 2))
			g.set_point_weight_scale(c, 1.0 if passa else PESO_BARREIRA)
		elif ent.info.get("passavel_todos", false) or ent.info.get("categoria", "") == "base":
			# canos e prédios comuns: todo mundo passa (só muros e torres seguram)
			g.set_point_solid(c, false)
			g.set_point_weight_scale(c, 1.0)
		elif ent.time < 0:  # minas e neutros
			g.set_point_solid(c, true)
		elif ent.time == t:
			g.set_point_solid(c, not ent.passavel_para(t))
			g.set_point_weight_scale(c, 1.0)
		elif ent.info.get("oculta", false):
			# armadilha escondida: o inimigo não sabe que ela existe
			g.set_point_solid(c, false)
			g.set_point_weight_scale(c, 1.0)
		else:
			g.set_point_solid(c, false)
			var peso := PESO_PREDIO
			if ent.info.get("categoria", "") == "barreira":
				peso = PESO_ESTACAS if ent.info.get("armadilha", false) else PESO_BARREIRA
			g.set_point_weight_scale(c, peso)


## Caminho em pontos do mundo (centros das células), sem o ponto inicial.
func caminho(time: int, de: Vector3, para: Vector3) -> PackedVector3Array:
	var g := grade(time)
	var a := _valida(g, Mapa.celula_de(de))
	var b := _valida(g, Mapa.celula_de(para))
	var res := PackedVector3Array()
	if a == b:
		res.append(Vector3(para.x, Mapa.altura_em(para), para.z))
		return res
	var ids := g.get_id_path(a, b, true)
	for i in range(1, ids.size()):
		res.append(Mapa.centro_celula(ids[i]))
	if not res.is_empty() and b == Mapa.celula_de(para):
		res[res.size() - 1] = Vector3(para.x, Mapa.altura_em(para), para.z)
	return res


## Caminho de barco (água), em pontos do mundo; vazio se não dá para chegar.
func caminho_agua(de: Vector3, para: Vector3) -> PackedVector3Array:
	var a := _valida(agua, Mapa.celula_de(de))
	var b := _valida(agua, Mapa.celula_de(para))
	var res := PackedVector3Array()
	if agua.is_point_solid(a) or agua.is_point_solid(b) or a == b:
		return res
	var ids := agua.get_id_path(a, b, true)
	for i in range(1, ids.size()):
		res.append(Vector3(ids[i].x + 0.5, 0, ids[i].y + 0.5))
	return res


## O barco chega de verdade em `para` (e não só até onde dá)?
func alcanca_agua(de: Vector3, para: Vector3) -> bool:
	var b := _valida(agua, Mapa.celula_de(para))
	var cam := caminho_agua(de, para)
	if cam.is_empty():
		return _valida(agua, Mapa.celula_de(de)) == b
	return Vector2(Mapa.celula_de(cam[cam.size() - 1]) - b).length() <= 2.0


func _valida(g: AStarGrid2D, c: Vector2i) -> Vector2i:
	c = Vector2i(clampi(c.x, 0, mapa.largura - 1), clampi(c.y, 0, mapa.altura - 1))
	if not g.is_point_solid(c):
		return c
	for r in range(1, 10):
		for x in range(c.x - r, c.x + r + 1):
			for z in range(c.y - r, c.y + r + 1):
				var p := Vector2i(x, z)
				if mapa.dentro(p) and not g.is_point_solid(p):
					return p
	return c
