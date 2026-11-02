import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

TEXTURE_DIR = Path("/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/models/iniciogame/textures")
TEXTURE_DIR.mkdir(parents=True, exist_ok=True)

def generate_highres_textures():
    random.seed(42)

    # 1. PISO DE MADEIRA NOBRE ENVELHECIDA (1024x1024 Dark Oak Planks)
    img_floor = Image.new("RGB", (1024, 1024), (46, 32, 22))
    draw = ImageDraw.Draw(img_floor)
    plank_h = 128
    for row, y in enumerate(range(0, 1024, plank_h)):
        # Variação sutil de tom por fileira
        shade = (row % 4) * 6 - 9
        r = max(25, min(80, 50 + shade))
        g = max(18, min(60, 36 + shade))
        b = max(12, min(45, 26 + shade))
        draw.rectangle([0, y, 1024, y + plank_h], fill=(r, g, b))
        
        # Divisão entre tábuas na mesma fileira (offset alternado)
        offset_x = (row * 340) % 1024
        for x_split in range(offset_x, 1024 + 512, 512):
            actual_x = x_split % 1024
            draw.line([(actual_x, y), (actual_x, y + plank_h)], fill=(15, 10, 6), width=3)
            # Pregos nas pontas
            draw.point((actual_x - 12, y + 20), fill=(10, 8, 6))
            draw.point((actual_x - 12, y + plank_h - 20), fill=(10, 8, 6))
            draw.point((actual_x + 12, y + 20), fill=(10, 8, 6))
            draw.point((actual_x + 12, y + plank_h - 20), fill=(10, 8, 6))

        # Ranhura profunda horizontal entre fileiras
        draw.line([(0, y), (1024, y)], fill=(12, 8, 5), width=4)
        draw.line([(0, y + 1), (1024, y + 1)], fill=(20, 14, 9), width=2)

        # Veios finos de madeira e anéis
        for _ in range(35):
            vy = y + random.randint(5, plank_h - 5)
            vx_start = random.randint(0, 700)
            vx_len = random.randint(80, 300)
            grain_col = (max(10, r - 12), max(8, g - 10), max(5, b - 8))
            draw.line([(vx_start, vy), (vx_start + vx_len, vy + random.randint(-3, 3))], fill=grain_col, width=1)

    img_floor = img_floor.filter(ImageFilter.GaussianBlur(0.6))
    img_floor.save(TEXTURE_DIR / "floor_wood.png")
    print("Created highres floor_wood.png")

    # 2. PAREDE DO APARTAMENTO DE MANHATTAN (1024x1024 Aged NYC Plaster with Wainscoting)
    img_wall = Image.new("RGB", (1024, 1024), (112, 104, 92))
    draw = ImageDraw.Draw(img_wall)

    # Textura de gesso e infiltração
    for y in range(0, 880, 8):
        for x in range(0, 1024, 8):
            noise = random.randint(-14, 14)
            c = (max(0, min(255, 112 + noise)), max(0, min(255, 104 + noise)), max(0, min(255, 92 + noise)))
            draw.rectangle([x, y, x + 8, y + 8], fill=c)

    # Faixa de moldura superior (Crown / Picture rail)
    draw.rectangle([0, 60, 1024, 85], fill=(75, 68, 58))
    draw.line([(0, 60), (1024, 60)], fill=(40, 35, 30), width=3)
    draw.line([(0, 85), (1024, 85)], fill=(35, 30, 25), width=4)

    # Friso intermediário (Chair rail)
    draw.rectangle([0, 540, 1024, 565], fill=(68, 55, 45))
    draw.line([(0, 540), (1024, 540)], fill=(35, 25, 20), width=3)
    draw.line([(0, 565), (1024, 565)], fill=(28, 20, 15), width=4)

    # Rodapé inferior pesado de madeira escura envernizada
    draw.rectangle([0, 880, 1024, 1024], fill=(38, 26, 18))
    draw.line([(0, 880), (1024, 880)], fill=(18, 12, 8), width=6)
    draw.line([(0, 910), (1024, 910)], fill=(55, 38, 26), width=3)
    draw.line([(0, 913), (1024, 913)], fill=(20, 14, 9), width=2)

    img_wall = img_wall.filter(ImageFilter.GaussianBlur(0.8))
    img_wall.save(TEXTURE_DIR / "wall_apartment.png")
    print("Created highres wall_apartment.png")

    # 3. PAPEL DE PAREDE DO CORREDOR VINTAGE (1024x1024 Burgundy Damask)
    img_hallway = Image.new("RGB", (1024, 1024), (58, 18, 22))
    draw = ImageDraw.Draw(img_hallway)
    for y in range(0, 1024, 128):
        for x in range(0, 1024, 128):
            # Medalhão damask estilizado
            draw.ellipse([x + 20, y + 20, x + 108, y + 108], outline=(100, 40, 32), width=4)
            draw.ellipse([x + 36, y + 36, x + 92, y + 92], outline=(125, 55, 42), width=3)
            # Flor de lis / arabesco central
            draw.polygon([(x + 64, y + 42), (x + 50, y + 74), (x + 64, y + 68), (x + 78, y + 74)], fill=(140, 68, 48))
            draw.ellipse([x + 58, y + 72, x + 70, y + 84], fill=(130, 60, 42))

    img_hallway = img_hallway.filter(ImageFilter.GaussianBlur(0.5))
    img_hallway.save(TEXTURE_DIR / "wall_hallway.png")
    print("Created highres wall_hallway.png")

    # 4. PORTA DE MADEIRA COM DETALHES CLÁSSICOS (512x1024)
    img_door = Image.new("RGB", (512, 1024), (72, 45, 28))
    draw = ImageDraw.Draw(img_door)
    # Moldura externa em relevo
    draw.rectangle([16, 16, 496, 1008], outline=(36, 22, 14), width=10)
    draw.rectangle([26, 26, 486, 998], outline=(95, 62, 40), width=4)

    # Painéis superiores de vidro fosco com quadriculado clássico
    draw.rectangle([54, 54, 236, 490], fill=(185, 202, 196), outline=(32, 20, 12), width=12)
    draw.rectangle([276, 54, 458, 490], fill=(185, 202, 196), outline=(32, 20, 12), width=12)
    for gy in range(110, 490, 60):
        draw.line([(54, gy), (236, gy)], fill=(145, 160, 155), width=4)
        draw.line([(276, gy), (458, gy)], fill=(145, 160, 155), width=4)
    # Divisão vertical dos vidros
    draw.line([(145, 54), (145, 490)], fill=(145, 160, 155), width=4)
    draw.line([(367, 54), (367, 490)], fill=(145, 160, 155), width=4)

    # Painéis chanfrados inferiores de madeira maciça
    draw.rectangle([54, 530, 236, 960], fill=(58, 35, 22), outline=(32, 18, 12), width=12)
    draw.rectangle([276, 530, 458, 960], fill=(58, 35, 22), outline=(32, 18, 12), width=12)
    draw.rectangle([70, 546, 220, 944], fill=(68, 42, 26), outline=(92, 58, 38), width=4)
    draw.rectangle([292, 546, 442, 944], fill=(68, 42, 26), outline=(92, 58, 38), width=4)

    # Olho mágico dourado
    draw.ellipse([244, 420, 268, 444], fill=(195, 155, 60), outline=(100, 75, 20), width=4)
    draw.ellipse([252, 428, 260, 436], fill=(20, 20, 25))

    img_door.save(TEXTURE_DIR / "door_wood.png")
    print("Created highres door_wood.png")

    # 5. ROSTO DO PETER PARKER / TOBEY MAGUIRE (512x512 High-Res)
    img_face = Image.new("RGB", (512, 512), (198, 146, 120))
    draw = ImageDraw.Draw(img_face)
    # Cabelo castanho penteado para o lado
    draw.rectangle([0, 0, 512, 140], fill=(32, 22, 16))
    draw.rectangle([0, 0, 80, 360], fill=(32, 22, 16))
    draw.rectangle([432, 0, 512, 360], fill=(32, 22, 16))
    # Mechas frontais de cabelo
    for bx in range(120, 390, 35):
        draw.polygon([(bx, 130), (bx + 18, 175), (bx + 35, 130)], fill=(38, 26, 18))

    # Sobrancelhas anguladas expressivas
    draw.line([(110, 200), (210, 190)], fill=(30, 20, 14), width=9)
    draw.line([(302, 190), (402, 200)], fill=(30, 20, 14), width=9)

    # Olhos cansados e marcantes
    draw.ellipse([130, 215, 196, 252], fill=(242, 242, 245), outline=(115, 65, 50), width=3)
    draw.ellipse([316, 215, 382, 252], fill=(242, 242, 245), outline=(115, 65, 50), width=3)
    # Íris azul/cinza
    draw.ellipse([152, 220, 184, 248], fill=(68, 98, 128))
    draw.ellipse([328, 220, 360, 248], fill=(68, 98, 128))
    draw.ellipse([162, 226, 174, 242], fill=(12, 12, 12))
    draw.ellipse([338, 226, 350, 242], fill=(12, 12, 12))
    # Brilho nos olhos
    draw.ellipse([168, 229, 172, 233], fill=(255, 255, 255))
    draw.ellipse([344, 229, 348, 233], fill=(255, 255, 255))

    # Olheiras profundas
    draw.arc([120, 230, 206, 275], start=10, end=170, fill=(145, 92, 72), width=5)
    draw.arc([306, 230, 392, 275], start=10, end=170, fill=(145, 92, 72), width=5)

    # Nariz esculpido com sombreamento
    draw.polygon([(256, 210), (242, 310), (270, 310)], fill=(182, 128, 104))
    draw.ellipse([236, 305, 276, 318], fill=(168, 114, 92))

    # Lábios fechados
    draw.line([(200, 370), (312, 370)], fill=(142, 80, 68), width=7)
    draw.line([(220, 370), (292, 370)], fill=(165, 98, 85), width=3)

    img_face = img_face.filter(ImageFilter.GaussianBlur(0.7))
    img_face.save(TEXTURE_DIR / "peter_face.png")
    print("Created highres peter_face.png")

    # 6. COLETE PUFFER ACOLCHOADO (512x512 Grey Quilted Vest)
    img_vest = Image.new("RGB", (512, 512), (64, 68, 76))
    draw = ImageDraw.Draw(img_vest)
    # Gomos acolchoados com sombra e luz 3D volumétrica
    for y in range(0, 512, 64):
        # Sombra na base do gomo
        draw.line([(0, y), (512, y)], fill=(32, 35, 40), width=6)
        # Meio do gomo com volume
        draw.rectangle([0, y + 6, 512, y + 50], fill=(72, 78, 86))
        # Luz no topo arredondado do gomo
        draw.line([(0, y + 16), (512, y + 16)], fill=(98, 105, 116), width=5)

    # Zíper frontal reforçado com puxador
    draw.line([(256, 0), (256, 512)], fill=(20, 22, 25), width=14)
    draw.line([(256, 0), (256, 512)], fill=(175, 175, 185), width=4)
    # Bolsos diagonais embutidos
    draw.line([(60, 360), (180, 420)], fill=(32, 35, 40), width=6)
    draw.line([(452, 360), (332, 420)], fill=(32, 35, 40), width=6)

    img_vest = img_vest.filter(ImageFilter.GaussianBlur(0.5))
    img_vest.save(TEXTURE_DIR / "peter_vest.png")
    print("Created highres peter_vest.png")

    # 7. MÁSCARA DO HOMEM-ARANHA COM TEIA E LENTES (512x512)
    img_mask = Image.new("RGB", (512, 512), (180, 16, 22))
    draw = ImageDraw.Draw(img_mask)
    # Micro-textura hexagonal do tecido do uniforme
    for y in range(0, 512, 8):
        for x in range(0, 512, 8):
            if (x + y) % 16 == 0:
                draw.point((x, y), fill=(155, 10, 16))

    # Teia de aranha tridimensional (Preta com relevo prateado estilo Sam Raimi)
    center = (256, 256)
    for r in range(40, 260, 40):
        # Sombra da teia
        draw.ellipse([center[0] - r, center[1] - r + 2, center[0] + r, center[1] + r + 2], outline=(25, 8, 10), width=5)
        # Linha prateada/grafite da teia
        draw.ellipse([center[0] - r, center[1] - r, center[0] + r, center[1] + r], outline=(65, 60, 62), width=3)

    for angle in range(0, 360, 22):
        rad = math.radians(angle)
        ex = int(center[0] + 250 * math.cos(rad))
        ey = int(center[1] + 250 * math.sin(rad))
        draw.line([center, (ex, ey + 2)], fill=(25, 8, 10), width=5)
        draw.line([center, (ex, ey)], fill=(70, 65, 68), width=3)

    # Lentes brancas triangulares clássicas com moldura preta emborrachada
    left_eye = [(100, 150), (230, 220), (145, 280)]
    right_eye = [(412, 150), (282, 220), (367, 280)]
    draw.polygon(left_eye, fill=(248, 250, 255), outline=(15, 15, 18))
    draw.polygon(right_eye, fill=(248, 250, 255), outline=(15, 15, 18))
    # Borda grossa da moldura da lente
    draw.line([left_eye[0], left_eye[1], left_eye[2], left_eye[0]], fill=(15, 15, 18), width=8)
    draw.line([right_eye[0], right_eye[1], right_eye[2], right_eye[0]], fill=(15, 15, 18), width=8)

    img_mask.save(TEXTURE_DIR / "spiderman_mask.png")
    print("Created highres spiderman_mask.png")

    # 8. VISTA NOTURNA DA JANELA DE MANHATTAN (512x512)
    img_window = Image.new("RGB", (512, 512), (12, 18, 30))
    draw = ImageDraw.Draw(img_window)
    # Céu noturno com gradiente
    for y in range(0, 512):
        shade_b = int(25 + (y / 512.0) * 35)
        draw.line([(0, y), (512, y)], fill=(8, 12, shade_b))

    # Silhuetas de edifícios e arranha-céus
    buildings = [
        (20, 200, 90, 512),
        (80, 150, 180, 512),
        (170, 240, 260, 512),
        (250, 120, 360, 512),
        (350, 180, 440, 512),
        (430, 220, 500, 512)
    ]
    for b in buildings:
        draw.rectangle([b[0], b[1], b[2], b[3]], fill=(15, 18, 24))
        # Janelas acesas nos prédios distantes
        for wy in range(b[1] + 20, 500, 25):
            for wx in range(b[0] + 12, b[2] - 12, 18):
                if random.random() > 0.45:
                    win_color = (255, 220, 140) if random.random() > 0.3 else (140, 180, 255)
                    draw.rectangle([wx, wy, wx + 6, wy + 10], fill=win_color)

    # Caixa d'água clássica nova-iorquina no topo de um prédio
    draw.rectangle([115, 110, 145, 150], fill=(20, 24, 30))
    draw.polygon([(105, 110), (130, 85), (155, 110)], fill=(25, 30, 38))

    img_window.save(TEXTURE_DIR / "window_view.png")
    print("Created highres window_view.png")

if __name__ == "__main__":
    generate_highres_textures()
