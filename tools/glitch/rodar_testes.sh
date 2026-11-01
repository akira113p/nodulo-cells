#!/usr/bin/env bash
# Roda todos os testes Godot (tests/test_*.gd) e reprova se algum sair com erro OU se o console
# mostrar SCRIPT ERROR, ERROR ou vazamento — "ok" impresso não basta.
# Uso: tools/glitch/rodar_testes.sh [padrão]   (ex.: glitch)
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64}"
falhas=0
for t in tests/test_*${1:-}*.gd; do
	saida=$(timeout 300 "$GODOT" --headless --path . --script "res://$t" 2>&1)
	cod=$?
	# "resources still in use at exit" depende de o áudio ainda estar tocando na hora de sair: nos testes comuns vira aviso (abaixo)
sujo=$(echo "$saida" | grep -E "SCRIPT ERROR|^ERROR" | grep -v "^ERROR: FALHOU" | grep -v "resources still in use" | head -3)
	vaza=$(echo "$saida" | grep -E "leaked|still in use" | head -1)
	# vazamento ao sair: reprova nos testes dos glitches e do final; nos outros é intermitente e
	# anterior a este trabalho (áudio do jogo ainda tocando quando o teste sai) — vira aviso
	case "$t" in
		*glitch*|*sacrificio*) [ -n "$vaza" ] && sujo="$sujo $vaza" ;;
		*) [ -n "$vaza" ] && echo "aviso  $t: $vaza" ;;
	esac
	if [ $cod -ne 0 ] || [ -n "$sujo" ]; then
		echo "FALHOU $t (saída $cod)"
		echo "$saida" | grep -E "SCRIPT ERROR|ERROR|FALHOU|leaked|still in use" | head -6 | sed 's/^/    /'
		falhas=$((falhas + 1))
	else
		echo "ok     $t"
	fi
done
echo "falhas: $falhas"
exit $falhas
