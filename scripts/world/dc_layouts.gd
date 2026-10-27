extends RefCounted
## Planta de cada andar do prédio da Nódulo (cada andar é uma fase). Os móveis são
## os sprites gerados em pixel-art/office (kind "office"); NPCs, itens, fontes e
## efeitos vêm do Dead Cells.
## Decor: x é o centro; "at" diz como y é usado: "floor" (base no chão, padrão),
## "wall" (centro em y) ou "ceil" (topo em y). "z": back (parede), mid (diante da
## parede), front (diante dos NPCs). "s" multiplica a escala; "f" espelha.
## Paredes: no modo parede ("open": false) tudo é concreto menos as "windows"; no
## salão aberto só os trechos de "walls" e os "pillars" são concreto. Quadros,
## relógios e lousas só vão em concreto.
## Luminárias: [x, y, "dome" | "linear"].

const ROOMS := {
	"saguao": {
		"ambient": Color(0.78, 0.8, 0.86),
		"open": false,
		"windows": [[420, 820]],
		"elevator": 975.0,
		"logo": [262, 196],
		"posters": [[175, 300, "Bank"], [1110, 300, "PrisonStart"]],
		"lamps": [[262, 104, "linear"], [560, 130, "dome"], [860, 150, "dome"], [1100, 130, "dome"]],
		"decor": [
			{"c": "exit_sign", "x": 80, "y": 392, "at": "wall", "z": "back"},
			{"c": "exit_sign", "x": 1210, "y": 392, "at": "wall", "z": "back"},
			{"c": "clock", "x": 372, "y": 262, "at": "wall", "z": "back"},
			{"c": "sign_recepcao", "x": 262, "y": 252, "at": "wall", "z": "back"},
			{"c": "wifi_sign", "x": 382, "y": 352, "at": "wall", "z": "back"},
			{"c": "directory", "x": 1110, "y": 226, "at": "wall", "z": "back"},
			{"c": "extinguisher_sign", "x": 1112, "y": 470, "at": "wall", "z": "back"},
			{"o": "elevator_panel", "x": 1065, "y": 480, "at": "wall", "z": "mid"},
			{"c": "plant_big", "x": 445, "z": "mid"},
			{"c": "floor_lamp", "x": 515, "z": "mid", "g": [0.62, 0.1, "#ffd28a", 130]},
			{"c": "water_dispenser", "x": 600, "z": "mid"},
			{"c": "sofa_set", "x": 790, "z": "mid"},
			{"c": "plant_flower", "x": 905, "z": "mid"},
			{"c": "plant_tall", "x": 1125, "z": "mid"},
			{"c": "rug_red", "x": 285, "y": 590, "z": "floor"},
			{"c": "reception", "x": 285, "z": "front"},
		],
	},
	"salao": {
		"ambient": Color(0.76, 0.8, 0.86),
		"open": true,
		"elevator": 230.0,
		"walls": [[-60, 330], [1000, 1260], [2580, 2860]],
		"pillars": [560, 1560, 2000],
		"posters": [[120, 270, "Distillery"], [1130, 180, "ClockTower"], [2690, 280, "Castle"]],
		"lamps": [[420, 150, "dome"], [760, 140, "dome"], [1460, 150, "dome"], [1760, 140, "dome"], [2080, 150, "dome"], [2400, 140, "dome"]],
		"decor": [
			{"c": "whiteboard", "x": 1075, "y": 300, "at": "wall", "z": "back"},
			{"c": "corkboard", "x": 1190, "y": 300, "at": "wall", "z": "back"},
			{"c": "clock", "x": 2690, "y": 380, "at": "wall", "z": "back"},
			{"c": "wifi_sign", "x": 120, "y": 360, "at": "wall", "z": "back"},
			{"o": "elevator_panel", "x": 318, "y": 480, "at": "wall", "z": "mid"},
			{"o": "server_rack", "x": 372, "z": "mid"},
			{"c": "desk_dual", "x": 560, "z": "mid"},
			{"c": "cubicle", "x": 760, "z": "mid"},
			{"c": "plant_b", "x": 855, "z": "mid"},
			{"c": "file_cabinet", "x": 945, "z": "mid"},
			{"c": "bookshelf", "x": 1312, "z": "mid"},
			{"c": "desk_lamp_pc", "x": 1460, "z": "mid", "g": [0.1, 0.1, "#ffd28a", 90]},
			{"c": "credenza", "x": 1650, "z": "mid"},
			{"c": "printer", "x": 1630, "y": 499, "z": "mid"},
			{"c": "box_open", "x": 1745, "z": "mid"},
			{"c": "desk_pc", "x": 1880, "z": "mid"},
			{"c": "bin_recycle", "x": 1995, "z": "mid"},
			{"c": "cubicle", "x": 2085, "z": "mid"},
			{"c": "desk_dual", "x": 2250, "z": "mid"},
			{"c": "water_dispenser", "x": 2355, "z": "mid"},
			{"c": "credenza", "x": 2440, "z": "mid"},
			{"c": "coffee_machine", "x": 2420, "y": 499, "z": "mid"},
			{"o": "arcade", "x": 2540, "z": "mid", "label": "Fliperama: Dead Cells"},
			{"o": "vending", "x": 2630, "z": "mid"},
			{"c": "plant_big", "x": 2740, "z": "mid"},
			{"c": "rug_blue", "x": 1460, "y": 590, "z": "floor"},
			{"c": "rug_blue", "x": 560, "y": 590, "z": "floor"},
		],
	},
	"laboratorio": {
		"ambient": Color(0.74, 0.76, 0.9),
		"open": false,
		"windows": [[440, 900], [1160, 1580]],
		"elevator": 200.0,
		"posters": [[300, 250, "Cavern"], [1030, 180, "StiltVillage"], [1690, 250, "Distillery"]],
		"lamps": [[560, 140, "dome"], [800, 150, "dome"], [1280, 140, "dome"], [1500, 150, "dome"]],
		"decor": [
			{"c": "whiteboard", "x": 1690, "y": 380, "at": "wall", "z": "back"},
			{"c": "clock", "x": 1030, "y": 300, "at": "wall", "z": "back"},
			{"c": "wifi_sign", "x": 330, "y": 340, "at": "wall", "z": "back"},
			{"o": "elevator_panel", "x": 288, "y": 480, "at": "wall", "z": "mid"},
			{"o": "server_rack", "x": 345, "z": "mid"},
			{"o": "server_rack", "x": 405, "z": "mid"},
			{"c": "desk_dual", "x": 600, "z": "mid"},
			{"o": "beanbag", "x": 790, "z": "front"},
			{"o": "arcade", "x": 960, "z": "mid", "label": "Fliperamas em teste"},
			{"o": "arcade", "x": 1030, "z": "mid"},
			{"o": "arcade", "x": 1100, "z": "mid"},
			{"c": "sofa_set", "x": 1255, "z": "mid"},
			{"c": "desk_pc", "x": 1475, "z": "mid"},
			{"c": "box_a", "x": 1625, "z": "mid"},
			{"c": "box_b", "x": 1630, "y": 527, "z": "mid"},
			{"c": "plant_big", "x": 1752, "z": "mid"},
			{"c": "rug_blue", "x": 1030, "y": 590, "z": "floor"},
		],
	},
	"gabinete": {
		"ambient": Color(0.8, 0.78, 0.76),
		"open": false,
		"windows": [[560, 1220]],
		"elevator": 170.0,
		"posters": [[400, 220, "Throne"]],
		"lamps": [[450, 140, "dome"], [930, 110, "linear"]],
		"trophies": [430, 314],
		"decor": [
			{"o": "wall_shelf", "x": 430, "y": 330, "at": "wall", "z": "back"},
			{"c": "clock", "x": 300, "y": 150, "at": "wall", "z": "back"},
			{"c": "painting_abstract", "x": 470, "y": 140, "at": "wall", "z": "back"},
			{"o": "elevator_panel", "x": 258, "y": 480, "at": "wall", "z": "mid"},
			{"c": "bookshelf", "x": 345, "z": "mid"},
			{"c": "plant_big", "x": 470, "z": "mid"},
			{"c": "sofa_set", "x": 660, "z": "mid"},
			{"c": "floor_lamp", "x": 790, "z": "mid", "g": [0.62, 0.1, "#ffd28a", 130]},
			{"o": "exec_chair", "x": 1060, "z": "mid"},
			{"c": "globe", "x": 1125, "z": "mid"},
			{"c": "file_cabinet", "x": 1195, "z": "mid"},
			{"c": "rug_red", "x": 930, "y": 590, "z": "floor"},
			{"o": "exec_desk", "x": 930, "z": "front"},
		],
	},
}

## Porta por estilo: folha e batente.
## Portas do catálogo: "leaf" é a folha dentro do batente, em frações da imagem.
const DOOR_PROPS := {
	"andar": {"c": "door_wood", "leaf": [0.15, 0.07, 0.7, 0.93]},
	"cofre": {"c": "door_wood", "leaf": [0.15, 0.07, 0.7, 0.93]},
	"rua": {"c": "door_glass", "leaf": [0.15, 0.07, 0.7, 0.93]},
}

## Fileiras de mesas ao fundo do salão aberto: [paralaxe, escala, chão, escurecimento].
const DEPTH_ROWS := [
	[0.62, 1.15, 486.0, 0.34],
	[0.8, 1.55, 526.0, 0.55],
]


static func room(room_id: String) -> Dictionary:
	return ROOMS.get(room_id, ROOMS["saguao"])
