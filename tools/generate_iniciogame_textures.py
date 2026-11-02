import math
from pathlib import Path
from PIL import Image, ImageDraw

TEXTURE_DIR = Path("/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/models/iniciogame/textures")
TEXTURE_DIR.mkdir(parents=True, exist_ok=True)

def generate_textures():
    # 1. PISO DE MADEIRA ESCURA (Dark Oak Planks)
    img_floor = Image.new("RGB", (512, 512), (52, 38, 28))
    draw = ImageDraw.Draw(img_floor)
    plank_h = 64
    for y in range(0, 512, plank_h):
        # Linha de divisão das tábuas
        draw.line([(0, y), (512, y)], fill=(20, 14, 10), width=3)
        # Variação de cor por tábua
        shade_offset = ((y // plank_h) % 3) * 8
        base_col = (48 + shade_offset, 34 + shade_offset, 24 + shade_offset)
        draw.rectangle([0, y + 3, 512, y + plank_h - 1], fill=base_col)
        # Veios da madeira
        for x in range(0, 512, 16):
            if (x + y) % 7 == 0:
                draw.line([(x, y+3), (x + 32, y + plank_h - 1)], fill=(32, 22, 16), width=1)
    img_floor.save(TEXTURE_DIR / "floor_wood.png")
    print("Created floor_wood.png")

    # 2. PAREDE DO APARTAMENTO (Aged NYC Plaster / Gesso Envelhecido)
    img_wall = Image.new("RGB", (512, 512), (105, 98, 88))
    draw = ImageDraw.Draw(img_wall)
    # Rodapé de madeira na parte inferior
    draw.rectangle([0, 470, 512, 512], fill=(42, 28, 20))
    draw.line([(0, 470), (512, 470)], fill=(22, 14, 10), width=4)
    # Manchas de infiltração e textura de reboco
    for y in range(0, 470, 8):
        for x in range(0, 512, 12):
            noise = ((x * 13 + y * 17) % 25) - 12
            c = (max(0, min(255, 105 + noise)), max(0, min(255, 98 + noise)), max(0, min(255, 88 + noise)))
            draw.point((x, y), fill=c)
    img_wall.save(TEXTURE_DIR / "wall_apartment.png")
    print("Created wall_apartment.png")

    # 3. PAPEL DE PAREDE DO CORREDOR (Vintage Burgundy Damask)
    img_hallway = Image.new("RGB", (512, 512), (65, 20, 22))
    draw = ImageDraw.Draw(img_hallway)
    # Padrão vintage repetitivo
    for y in range(0, 512, 64):
        for x in range(0, 512, 64):
            draw.ellipse([x + 16, y + 16, x + 48, y + 48], outline=(110, 45, 35), width=3)
            draw.rectangle([x + 28, y + 28, x + 36, y + 36], fill=(130, 60, 40))
    img_hallway.save(TEXTURE_DIR / "wall_hallway.png")
    print("Created wall_hallway.png")

    # 4. PORTA DE MADEIRA CLÁSSICA COM VIDRO FOSCO
    img_door = Image.new("RGB", (512, 1024), (75, 48, 30))
    draw = ImageDraw.Draw(img_door)
    # Molduras chanfradas
    draw.rectangle([20, 20, 492, 1004], outline=(40, 24, 15), width=8)
    # Painéis de vidro fosco superiores (translúcidos esverdeados/âmbar)
    draw.rectangle([60, 60, 230, 480], fill=(180, 195, 190), outline=(35, 22, 14), width=10)
    draw.rectangle([282, 60, 452, 480], fill=(180, 195, 190), outline=(35, 22, 14), width=10)
    # Grade fosca nos vidros
    for vy in range(90, 480, 50):
        draw.line([(60, vy), (230, vy)], fill=(150, 165, 160), width=3)
        draw.line([(282, vy), (452, vy)], fill=(150, 165, 160), width=3)
    # Painéis de madeira inferiores
    draw.rectangle([60, 540, 452, 950], fill=(62, 38, 24), outline=(35, 22, 14), width=12)
    img_door.save(TEXTURE_DIR / "door_wood.png")
    print("Created door_wood.png")

    # 5. ROSTO DO PETER PARKER (Tobey Maguire - Tom de pele, olhos, cansaço)
    img_face = Image.new("RGB", (256, 256), (195, 142, 115))
    draw = ImageDraw.Draw(img_face)
    # Cabelo castanho escuro no topo e laterais
    draw.rectangle([0, 0, 256, 75], fill=(35, 24, 18))
    draw.rectangle([0, 0, 40, 180], fill=(35, 24, 18))
    draw.rectangle([216, 0, 256, 180], fill=(35, 24, 18))
    # Sobrancelhas inclinadas e expressivas
    draw.line([(55, 100), (105, 95)], fill=(30, 20, 15), width=5)
    draw.line([(151, 95), (201, 100)], fill=(30, 20, 15), width=5)
    # Olhos cansados e expressivos
    draw.ellipse([65, 108, 98, 126], fill=(240, 240, 240), outline=(130, 80, 65), width=2)
    draw.ellipse([158, 108, 191, 126], fill=(240, 240, 240), outline=(130, 80, 65), width=2)
    # Íris azul/cinza (olhos de Tobey Maguire)
    draw.ellipse([76, 112, 92, 124], fill=(65, 95, 125))
    draw.ellipse([164, 112, 180, 124], fill=(65, 95, 125))
    draw.ellipse([81, 115, 87, 121], fill=(10, 10, 10))
    draw.ellipse([169, 115, 175, 121], fill=(10, 10, 10))
    # Olheiras (sombreado de exaustão sob os olhos)
    draw.arc([60, 115, 103, 138], start=10, end=170, fill=(145, 95, 75), width=3)
    draw.arc([153, 115, 196, 138], start=10, end=170, fill=(145, 95, 75), width=3)
    # Nariz
    draw.line([(128, 110), (124, 155)], fill=(160, 110, 85), width=3)
    draw.line([(120, 155), (136, 155)], fill=(150, 100, 80), width=3)
    # Boca fechada e pensativa
    draw.line([(100, 185), (156, 185)], fill=(140, 75, 65), width=4)
    img_face.save(TEXTURE_DIR / "peter_face.png")
    print("Created peter_face.png")

    # 6. COLETE PUFFER ACOLCHOADO (Grey Quilted Vest)
    img_vest = Image.new("RGB", (256, 256), (70, 75, 82))
    draw = ImageDraw.Draw(img_vest)
    # Gomos acolchoados horizontais (quilted horizontal lines)
    for y in range(0, 256, 32):
        draw.line([(0, y), (256, y)], fill=(40, 44, 48), width=4)
        draw.line([(0, y+2), (256, y+2)], fill=(95, 100, 110), width=2)
    # Zíper frontal preto/metálico
    draw.line([(128, 0), (128, 256)], fill=(25, 25, 28), width=8)
    draw.line([(128, 0), (128, 256)], fill=(180, 180, 190), width=2)
    img_vest.save(TEXTURE_DIR / "peter_vest.png")
    print("Created peter_vest.png")

    # 7. MÁSCARA DO HOMEM-ARANHA (Spider-Man Mask with Webbing & Eyes)
    img_mask = Image.new("RGB", (256, 256), (185, 20, 24))
    draw = ImageDraw.Draw(img_mask)
    # Teia preta de aranha
    center = (128, 128)
    for r in range(25, 150, 25):
        draw.ellipse([center[0] - r, center[1] - r, center[0] + r, center[1] + r], outline=(25, 15, 15), width=3)
    for angle in range(0, 360, 30):
        rad = math.radians(angle)
        ex = int(center[0] + 140 * math.cos(rad))
        ey = int(center[1] + 140 * math.sin(rad))
        draw.line([center, (ex, ey)], fill=(25, 15, 15), width=3)
    # Lentes brancas angulares dos olhos com contorno preto
    left_eye = [(50, 80), (115, 115), (75, 140)]
    right_eye = [(206, 80), (141, 115), (181, 140)]
    draw.polygon(left_eye, fill=(245, 245, 250), outline=(20, 20, 20))
    draw.polygon(right_eye, fill=(245, 245, 250), outline=(20, 20, 20))
    img_mask.save(TEXTURE_DIR / "spiderman_mask.png")
    print("Created spiderman_mask.png")

    # 8. CALÇA JEANS AZUL ESCURO
    img_jeans = Image.new("RGB", (256, 256), (38, 55, 78))
    draw = ImageDraw.Draw(img_jeans)
    for y in range(0, 256, 4):
        for x in range(0, 256, 4):
            if (x + y) % 6 == 0:
                draw.point((x, y), fill=(52, 72, 102))
    img_jeans.save(TEXTURE_DIR / "peter_jeans.png")
    print("Created peter_jeans.png")

    # 9. COBERTOR DA CAMA (Plaid / Xadrez vintage)
    img_bed = Image.new("RGB", (256, 256), (42, 60, 52))
    draw = ImageDraw.Draw(img_bed)
    for y in range(0, 256, 32):
        draw.line([(0, y), (256, y)], fill=(85, 45, 35), width=6)
    for x in range(0, 256, 32):
        draw.line([(x, 0), (x, 256)], fill=(75, 95, 80), width=4)
    img_bed.save(TEXTURE_DIR / "bed_blanket.png")
    print("Created bed_blanket.png")

if __name__ == "__main__":
    generate_textures()
