class_name Acabamento
extends RefCounted
## Passadas de acabamento que rodam em todo modelo depois de montado, antes de
## virar malha. Não mudam a forma (só repintam voxels que já existem), então
## valem para qualquer facção sem quebrar elmo, chapéu ou animação.
##   unidade(v)          luz de cima para baixo e sobrancelha sobre os olhos
##   estrutura(v, pal)   tijolos em fiadas, rodapé de pedra, pedras de canto


# --- Bonecos ------------------------------------------------------------------

## Volume pintado: o alto do boneco pega mais luz que os pés (como num
## diorama iluminado de cima) e cada olho ganha uma sobrancelha escura.
static func unidade(v: VoxelBuilder) -> void:
	if v.voxels.is_empty():
		return
	var y_min := 1 << 20
	var y_max := -(1 << 20)
	for p: Vector3i in v.voxels:
		y_min = mini(y_min, p.y)
		y_max = maxi(y_max, p.y)
	var alto := maxf(1.0, float(y_max - y_min))
	var olhos: Array[Vector3i] = []
	for p: Vector3i in v.voxels:
		var dados: Array = v.voxels[p]
		var cor: Color = dados[0]
		if _quase(cor, CriaturasVoxel.OLHO):
			olhos.append(p)
		if float(dados[1]) > 0.0:
			continue  # o que brilha não leva sombra
		var k := float(p.y - y_min) / alto
		var f := lerpf(0.86, 1.06, k)
		# barriga de baixo (faces que olham para o chão) um pouco mais escura
		if not v.voxels.has(p + Vector3i.DOWN) and p.y > y_min:
			f *= 0.9
		dados[0] = Color(cor.r * f, cor.g * f, cor.b * f, cor.a)
	for p in olhos:
		var cima := p + Vector3i.UP
		if not v.voxels.has(cima):
			continue
		var dc: Array = v.voxels[cima]
		var c: Color = dc[0]
		# só sobre pele/pelo (tons quentes), nunca sobre elmo ou capuz
		if float(dc[1]) == 0.0 and c.r > c.b + 0.06 and c.r > 0.3 and not _quase(c, CriaturasVoxel.OLHO):
			dc[0] = c.darkened(0.42)


## Faixa na cor do time, na diagonal do peito e das costas, para os modelos
## que nasceram sem a cor do jogador. Só repinta a casca do tronco.
static func faixa_time(v: VoxelBuilder, cor: Color) -> void:
	var parte := "tronco" if v.partes.has("tronco") else ""
	if parte == "":
		return
	var pts: Array[Vector3i] = []
	var mn := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var mx := -mn
	for p: Vector3i in v.voxels:
		if v.dono[p] != parte:
			continue
		pts.append(p)
		mn = Vector3i(mini(mn.x, p.x), mini(mn.y, p.y), mini(mn.z, p.z))
		mx = Vector3i(maxi(mx.x, p.x), maxi(mx.y, p.y), maxi(mx.z, p.z))
	if pts.size() < 12 or mx.x - mn.x < 3 or mx.y - mn.y < 3:
		return
	for p in pts:
		var frente := not v.voxels.has(p + Vector3i(0, 0, 1))
		var costas := not v.voxels.has(p + Vector3i(0, 0, -1))
		if not (frente or costas):
			continue
		var dados: Array = v.voxels[p]
		if float(dados[1]) > 0.0:
			continue
		var u := float(p.x - mn.x) / float(mx.x - mn.x)
		var t := float(p.y - mn.y) / float(mx.y - mn.y)
		var dist := absf(u - t) if frente else absf(u - (1.0 - t))
		if dist < 0.16:
			dados[0] = cor if dist < 0.09 else cor.darkened(0.3)


# --- Prédios ------------------------------------------------------------------

## Pedra assentada: tijolos de dois voxels em fiadas desencontradas, faixa
## de rodapé mais escura na primeira fiada e pedras claras alternadas nos
## cantos. Só mexe nas cores de parede/pedra/base da paleta.
static func estrutura(v: VoxelBuilder, pal: Dictionary, extras: Array = []) -> void:
	var parede: Color = pal["parede"]
	var pedra: Color = pal["pedra"]
	var base: Color = pal["base"]
	var horiz: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for p: Vector3i in v.voxels:
		var dados: Array = v.voxels[p]
		var cor: Color = dados[0]
		var eh_parede := _quase(cor, parede)
		var eh_pedra := _quase(cor, pedra)
		for ex: Color in extras:
			if _quase(cor, ex):
				eh_pedra = true
		if not (eh_parede or eh_pedra or _quase(cor, base)):
			continue
		var lados := 0
		for d in horiz:
			if not v.voxels.has(p + d):
				lados += 1
		if lados == 0 and v.voxels.has(p + Vector3i.UP):
			continue  # miolo, ninguém vê
		# tijolo: dois voxels por peça, fiada sim fiada não deslocada
		var tijolo := floori(float(p.x + p.z + (p.y % 2)) / 2.0)
		var h := VoxelBuilder.aleatorio(Vector3i(tijolo, p.y, (p.x - p.z) >> 3), 91)
		var f := 1.0 + (h - 0.5) * 0.2
		var nova := Color(cor.r * f, cor.g * f, cor.b * f)
		if eh_parede and p.y == 1 and lados > 0:
			nova = pedra.darkened(0.08 + h * 0.06)  # rodapé
		elif lados >= 2 and p.y > 1 and (eh_parede or eh_pedra):
			# canto: pedras grandes alternando claro/escuro
			nova = cor.lightened(0.14) if (p.y / 2) % 2 == 0 else cor.darkened(0.06)
		dados[0] = nova


static func _quase(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.02
