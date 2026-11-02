#!/usr/bin/env bash
# Refaz o movimento da abertura a partir do vídeo de referência.
#   tools/intro/mocap/gerar.sh            -> retarget + ajuste + acabamento + dedos + rosto + avaliação
#   tools/intro/mocap/gerar.sh --captura  -> antes, roda o MediaPipe de novo (quadros, corpo, mãos, rosto)
# Ambiente: ~/.cache/nodulo_mocap/mp_env (mediapipe, opencv, numpy, scipy) e os modelos .task em
# ~/.cache/nodulo_mocap/models (pose_landmarker_heavy, hand_landmarker, face_landmarker).
set -euo pipefail
cd "$(dirname "$0")/../../.."
M="$HOME/.cache/nodulo_mocap"
PY="$M/mp_env/bin/python"
D=tools/intro/mocap/dados
VIDEO="${VIDEO:-$HOME/Downloads/iniciogame.mp4}"
if [[ "${1:-}" == "--captura" ]]; then
	mkdir -p "$M/ref/full"
	ffmpeg -v error -y -i "$VIDEO" "$M/ref/full/f_%04d.png"
	"$PY" tools/intro/mocap/run_pose.py "$M/ref/full" "$M/models/pose_landmarker_heavy.task" $D/pose.json 1 494
	"$PY" tools/intro/mocap/run_hands.py "$M/ref/full" "$M/models/hand_landmarker.task" $D/pose.json $D/hands.json 38 494
	"$PY" tools/intro/mocap/run_face.py "$M/ref/full" "$M/models/face_landmarker.task" $D/face.json 495 749
fi
"$PY" -u tools/intro/mocap/retarget.py $D/pose.json $D/rig.json "$M/corpo_fit.json"
"$PY" tools/intro/mocap/polish.py $D/rig.json "$M/corpo_fit.json" assets/intro/mocap_corpo.json
"$PY" tools/intro/mocap/postura.py $D/rig.json assets/intro/mocap_corpo.json
"$PY" tools/intro/mocap/autoral.py $D/rig.json assets/intro/mocap_corpo.json
"$PY" tools/intro/mocap/maos.py $D/hands.json $D/rig.json assets/intro/mocap_corpo.json
"$PY" tools/intro/mocap/fingers.py $D/hands.json $D/rig.json assets/intro/mocap_corpo.json
"$PY" tools/intro/mocap/face_to_asset.py $D/face.json assets/intro/mocap_rosto.json
"$PY" tools/intro/mocap/avaliar.py $D/pose.json $D/rig.json assets/intro/mocap_corpo.json
