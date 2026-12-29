class_name TirosVoxel
extends RefCounted
## Modelos dos projéteis das torres de cada facção. Frente em +Z.

const OSSO := Color("#e6dcc4")
const FERRO := Color("#3a3d42")
const BRONZE := Color("#b0803a")


## Devolve o modelo (ou null se o nome não é um projétil daqui).
static func modelo(nome: String) -> VoxelBuilder:
	match nome:
		"flecha_goblin": return _flecha_goblin()
		"arpao": return _arpao(FERRO, Color("#8a929c"), 0.05)
		"arpao_coral": return _arpao(BRONZE, Color("#c8a060"), 0.05, true)
		"arpao_grande": return _arpao(BRONZE, Color("#c8a060"), 0.08, true)
		"barril_polvora": return _barril()
		"bola_neve": return _bola_neve()
		"lanca_luz": return _lanca_luz()
		"cristal_gelo": return _cristal(Color("#cfefff"), 1.4)
		"cristal_negro": return _cristal(Color("#7a4aaa"), 1.6)
		"espinho_osso": return _espinho(OSSO, Color("#c070ff"), 0.05)
		"lanca_osso": return _lanca_osso()
		"cranio": return _cranio()
		"bala_coral": return _bala_coral()
		"rebite": return _rebite()
		"virote_aco": return _virote_aco()
		"bala_vapor": return _bala_vapor()
		"capsula_cryo": return _capsula()
		"espinho": return _espinho(Color("#5a8a2a"), Color("#2a1a10"), 0.05)
		"presa": return _presa()
		"pedra_musgo": return _pedra_musgo()
	return null


static func _flecha_goblin() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(0, 0, -6), Vector3i(0, 0, -1), Color("#7a5a3a"))
	v.caixa(Vector3i(0, 1, 0), Vector3i(0, 1, 5), Color("#6b4a2a"))  # haste torta
	v.caixa(Vector3i(-1, 1, 6), Vector3i(1, 1, 6), Color("#8a5a3a"))  # ponta enferrujada
	v.por(Vector3i(0, 1, 7), Color("#8a5a3a"))
	for p: Vector3i in [Vector3i(0, 1, -6), Vector3i(0, -1, -6), Vector3i(0, 1, -5)]:
		v.por(p, Color("#5a8a2a"))
	return v


static func _arpao(haste: Color, ponta: Color, t: float, coral := false) -> VoxelBuilder:
	var v := VoxelBuilder.new(t)
	v.caixa(Vector3i(0, 0, -6), Vector3i(0, 0, 5), haste, 0.0, 0.35)
	v.caixa(Vector3i(-1, 0, 5), Vector3i(1, 0, 5), ponta, 0.0, 0.3)  # farpas
	v.caixa(Vector3i(-1, 0, 4), Vector3i(-1, 0, 4), ponta)
	v.caixa(Vector3i(1, 0, 4), Vector3i(1, 0, 4), ponta)
	v.caixa(Vector3i(0, 0, 6), Vector3i(0, 0, 7), ponta, 0.0, 0.3)
	v.caixa(Vector3i(-1, -1, -6), Vector3i(1, 1, -6), ponta.darkened(0.2))  # argola
	v.esvaziar(Vector3i(0, 0, -6), Vector3i(0, 0, -6))
	if coral:
		v.por(Vector3i(0, 1, -2), Color("#e8708a"))
		v.por(Vector3i(0, -1, 1), Color("#d8d4c0"))
	return v


static func _barril() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.06)
	for z in range(-3, 4):
		var r := 2.2 if absi(z) < 2 else 1.8
		for x in range(-3, 3):
			for y in range(-3, 3):
				if Vector2(x + 0.5, y + 0.5).length() <= r:
					v.por(Vector3i(x, y, z), FERRO if absi(z) == 2 else Color("#6b4a2a").darkened(0.08 * float((x + y) % 2)))
	v.por(Vector3i(0, 0, 4), Color("#5a4a30"))
	v.por(Vector3i(0, 0, 5), Color("#ffb02e"), 3.0)
	return v


static func _bola_neve() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.07)
	v.esfera(Vector3.ZERO, 2.2, Color("#f0f8ff"), 0.4, 0.3)
	v.pintar(Vector3i(1, 1, 1), Color("#8a8a8a"))
	v.pintar(Vector3i(-1, 0, 1), Color("#6b4a2a"))
	return v


static func _lanca_luz() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(0, 0, -8), Vector3i(0, 0, 6), Color("#fff4c8"), 3.0, 0.1)
	v.caixa(Vector3i(-1, 0, 5), Vector3i(1, 0, 6), Color("#ffe08a"), 3.0, 0.1)
	v.caixa(Vector3i(0, -1, 5), Vector3i(0, 1, 6), Color("#ffe08a"), 3.0, 0.1)
	v.caixa(Vector3i(0, 0, 7), Vector3i(0, 0, 9), Color("#ffffff"), 4.0, 0.1)
	return v


static func _cristal(cor: Color, brilho: float) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.cristal(Vector3(0, 0, -3), Vector3.BACK, 8.0, 1.6, cor, brilho)
	return v


static func _espinho(cor: Color, ponta: Color, t: float) -> VoxelBuilder:
	var v := VoxelBuilder.new(t)
	v.caixa(Vector3i(-1, -1, -5), Vector3i(0, 0, -2), cor.darkened(0.1))
	v.caixa(Vector3i(-1, -1, -1), Vector3i(0, -1, 2), cor)
	v.caixa(Vector3i(0, -1, 3), Vector3i(0, -1, 5), cor.lightened(0.1))
	v.por(Vector3i(0, -1, 6), ponta, 1.5 if ponta.v > 0.5 else 0.0)
	return v


static func _lanca_osso() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.08)
	for z in range(-6, 6):
		v.por(Vector3i(0, 0, z), OSSO.darkened(0.06 * float(z % 2)))
		if z % 3 == 0:
			v.por(Vector3i(-1, 0, z), OSSO.darkened(0.1))
			v.por(Vector3i(1, 0, z), OSSO.darkened(0.1))
	v.caixa(Vector3i(0, 0, 6), Vector3i(0, 0, 8), Color("#d8c8b0"))
	v.por(Vector3i(0, 1, -5), Color("#c070ff"), 2.2)
	return v


static func _cranio() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.07)
	v.esfera(Vector3(0, 0.5, 0), 2.3, OSSO)
	v.caixa(Vector3i(-1, -2, 0), Vector3i(0, -1, 2), OSSO.darkened(0.1))
	v.pintar(Vector3i(-1, 0, 2), Color("#c070ff"), 3.0)
	v.pintar(Vector3i(1, 0, 2), Color("#c070ff"), 3.0)
	v.por(Vector3i(-1, 0, 2), Color("#c070ff"), 3.0)
	v.por(Vector3i(0, 0, 2), Color("#c070ff"), 3.0)
	return v


static func _bala_coral() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.08)
	v.esfera(Vector3.ZERO, 1.8, Color("#2a3034"))
	v.pintar(Vector3i(1, 1, 0), Color("#e8708a"))
	v.pintar(Vector3i(-1, 0, 1), Color("#d8d4c0"))
	v.pintar(Vector3i(0, -1, -1), Color("#f0a060"))
	v.por(Vector3i(0, 2, 0), Color("#e8708a"))
	return v


static func _rebite() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.04)
	v.caixa(Vector3i(0, 0, -3), Vector3i(0, 0, 3), Color("#ffb060"), 2.6, 0.2)
	v.caixa(Vector3i(-1, -1, -3), Vector3i(1, 1, -3), Color("#ff8a3a"), 2.0, 0.2)
	v.por(Vector3i(0, 0, 4), Color("#fff0c0"), 3.5)
	return v


static func _virote_aco() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.07)
	v.caixa(Vector3i(0, 0, -6), Vector3i(0, 0, 6), Color("#c8ccd0"), 0.0, 0.25)
	v.caixa(Vector3i(-1, -1, 6), Vector3i(0, 0, 7), Color("#e8ecf0"), 0.0, 0.2)
	for p: Vector3i in [Vector3i(-1, 0, -6), Vector3i(1, 0, -6), Vector3i(0, 1, -6), Vector3i(0, -1, -6)]:
		v.por(p, BRONZE, 0.0, 0.3)
	return v


static func _bala_vapor() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.07)
	v.caixa(Vector3i(-1, -1, -3), Vector3i(0, 0, 2), Color("#4a4d52"), 0.0, 0.35)
	v.caixa(Vector3i(-2, -1, -1), Vector3i(1, 0, -1), BRONZE, 0.0, 0.3)
	v.caixa(Vector3i(-1, -2, -1), Vector3i(0, 1, -1), BRONZE, 0.0, 0.3)
	v.caixa(Vector3i(-1, -1, 3), Vector3i(0, 0, 3), Color("#6a6e74"), 0.0, 0.3)
	v.caixa(Vector3i(-1, -1, -4), Vector3i(0, 0, -4), Color("#ff9a4a"), 2.0)
	return v


static func _capsula() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(-1, -1, -3), Vector3i(0, 0, 3), Color("#c8ccd0"), 0.0, 0.3)
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 0, 1), Color("#8fe3ff"), 2.4, 0.1)
	v.caixa(Vector3i(-1, -1, 4), Vector3i(0, 0, 4), Color("#3a7ab8"))
	return v


static func _presa() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.07)
	for z in range(-5, 7):
		var y := int(round(-0.04 * float((z - 1) * (z - 1)) + 1.0))
		v.por(Vector3i(0, y, z), OSSO if z < 4 else Color("#f4efe0"))
		if z < 0:
			v.por(Vector3i(-1, y, z), OSSO.darkened(0.08))
	v.por(Vector3i(0, 0, -6), Color("#8a5a3a"))
	return v


static func _pedra_musgo() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.1)
	v.esfera(Vector3.ZERO, 2.2, Color("#7a7268"))
	v.pintar(Vector3i(0, 1, 0), Color("#5a8a3a"))
	v.pintar(Vector3i(1, 1, -1), Color("#4a7a2a"))
	v.pintar(Vector3i(-1, 1, 1), Color("#5a8a3a"))
	v.por(Vector3i(0, 2, 0), Color("#5a8a3a"))
	return v
