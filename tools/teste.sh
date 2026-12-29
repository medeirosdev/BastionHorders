#!/bin/bash
# Roda o jogo para testes automáticos sem atrapalhar: sem som e com a janela
# sem foco, no canto da tela do notebook. O override.cfg temporário vale antes
# da janela ser criada e é apagado ao sair.
# Uso: tools/teste.sh --resolution 1280x720 -- --tempo=8 --captura=x.png
cd "$(dirname "$0")/.."
cat > override.cfg <<CFG
[display]
window/size/no_focus=true
window/size/initial_position_type=0
window/size/initial_position=Vector2i(6000, 6000)
window/vsync/vsync_mode=0
CFG
trap 'rm -f override.cfg' EXIT
CENA=${CENA:-res://scenes/partida/partida.tscn}
BASTION_ESCONDIDO=1 godot --audio-driver Dummy --path . "$CENA" "$@"
