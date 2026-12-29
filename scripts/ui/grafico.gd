class_name Grafico
extends Control
## Gráfico de linhas da tela final: uma linha por jogador (na cor dele) ao
## longo da partida. `serie` escolhe a coluna do histórico (1 = exército,
## 2 = ouro coletado).

var partida: Partida
var serie := 1
var titulo := ""
var _fonte: Font = preload("res://assets/fonts/Inter-SemiBold.otf")


func _ready() -> void:
	custom_minimum_size = Vector2(420, 190)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2(44, 26), size - Vector2(56, 50))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.85))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.54, 0.42, 0.2, 0.6), false, 1.0)
	draw_string(_fonte, Vector2(12, 18), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e9c27a"))
	var maximo := 1.0
	var t_max := maxf(10.0, partida.tempo)
	for j in partida.jogadores:
		for amostra: Array in partida.estatisticas.historico.get(j.idx, []):
			maximo = maxf(maximo, float(amostra[serie]))
	maximo = _redondo(maximo)
	# grade
	for k in 5:
		var y := r.end.y - r.size.y * k / 4.0
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.07), 1.0)
		draw_string(_fonte, Vector2(4, y + 4), _curto(maximo * k / 4.0), HORIZONTAL_ALIGNMENT_RIGHT, 36, 10, Color(1, 1, 1, 0.45))
	for k in 5:
		var x := r.position.x + r.size.x * k / 4.0
		var seg := int(t_max * k / 4.0)
		draw_string(_fonte, Vector2(x - 20, r.end.y + 16), "%d:%02d" % [seg / 60, seg % 60], HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color(1, 1, 1, 0.45))
	for j in partida.jogadores:
		var pts := PackedVector2Array([Vector2(r.position.x, r.end.y)])
		for amostra: Array in partida.estatisticas.historico.get(j.idx, []):
			var px := r.position.x + r.size.x * clampf(float(amostra[0]) / t_max, 0.0, 1.0)
			var py := r.end.y - r.size.y * clampf(float(amostra[serie]) / maximo, 0.0, 1.0)
			pts.append(Vector2(px, py))
		if pts.size() >= 2:
			draw_polyline(pts, Color(j.cor.lightened(0.15), 0.95), 2.5, true)
			draw_circle(pts[pts.size() - 1], 3.5, j.cor.lightened(0.3))


## Arredonda o topo do eixo para que as 4 divisões caiam em números inteiros redondos.
static func _redondo(v: float) -> float:
	v = maxf(v, 4.0)
	var passo := pow(10.0, floorf(log(v / 4.0) / log(10.0)))
	for m in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if passo * m * 4.0 >= v and (passo * m >= 1.0 and is_equal_approx(fmod(passo * m, 1.0), 0.0) or passo * m * 4.0 >= 1000.0):
			return passo * m * 4.0
	return ceilf(v / 4.0) * 4.0


static func _curto(v: float) -> String:
	if v >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return str(roundi(v))
