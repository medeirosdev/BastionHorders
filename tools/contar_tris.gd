extends SceneTree
func _init() -> void:
	for n in ["arvore_0", "arvore_1", "arvore_2", "pinheiro_0", "pinheiro_1", "rocha_0", "rocha_1", "mina"]:
		var m: ArrayMesh = ModelosRTS.malha(n)
		var idx: PackedInt32Array = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		print(n, ": ", idx.size() / 3, " tris")
	var mapa := Mapa.new()
	mapa.gerar(7, 4, true)
	var arv := 0
	for x in mapa.largura:
		for z in mapa.altura:
			if mapa.tipo_terreno(Vector2i(x, z)) == Mapa.Terreno.ARVORE:
				arv += 1
	print("arvores: ", arv)
	var m := mapa._malha_chunk(1, 1)
	print("chunk tris: ", (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	mapa.free()
	quit()
