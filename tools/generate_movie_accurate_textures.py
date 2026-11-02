import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

TEXTURE_DIR = Path("/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/models/iniciogame/textures")
TEXTURE_DIR.mkdir(parents=True, exist_ok=True)

def generate_textures():
    random.seed(101)

    # 1. PORTA MARFIM ENVELHECIDA FIEL AO FILME (512x1024)
    # No filme a porta é esmalte marfim/creme desgastado com batente escuro
    img_door = Image.new("RGB", (512, 1024), (195, 185, 170))
    draw = ImageDraw.Draw(img_door)
    # Sombreamento nas bordas da moldura
    draw.rectangle([16, 16, 496, 1008], outline=(140, 130, 115), width=8)
    draw.rectangle([28, 28, 484, 996], outline=(220, 212, 198), width=4)

    # Painéis de vidro fosco verticais superiores (esverdeado/âmbar fosco com textura de privacidade)
    draw.rectangle([54, 54, 236, 490], fill=(175, 192, 185), outline=(130, 120, 105), width=10)
    draw.rectangle([276, 54, 458, 490], fill=(175, 192, 185), outline=(130, 120, 105), width=10)
    # Grade de ripas de madeira entre os vidros
    for gy in range(110, 490, 65):
        draw.line([(54, gy), (236, gy)], fill=(150, 140, 125), width=4)
        draw.line([(276, gy), (458, gy)], fill=(150, 140, 125), width=4)
    draw.line([(145, 54), (145, 490)], fill=(150, 140, 125), width=4)
    draw.line([(367, 54), (367, 490)], fill=(150, 140, 125), width=4)

    # Painéis chanfrados inferiores de madeira pintada
    draw.rectangle([54, 530, 236, 960], fill=(185, 175, 160), outline=(130, 120, 105), width=10)
    draw.rectangle([276, 530, 458, 960], fill=(185, 175, 160), outline=(130, 120, 105), width=10)
    draw.rectangle([70, 546, 220, 944], fill=(202, 192, 178), outline=(150, 140, 125), width=4)
    draw.rectangle([292, 546, 442, 944], fill=(202, 192, 178), outline=(150, 140, 125), width=4)

    # Olho mágico dourado e desgaste ao redor da fechadura
    draw.ellipse([244, 420, 268, 444], fill=(195, 155, 60), outline=(100, 75, 20), width=4)
    draw.ellipse([252, 428, 260, 436], fill=(20, 20, 25))
    # Chapa de proteção da fechadura
    draw.rectangle([450, 500, 480, 580], fill=(180, 145, 55), outline=(120, 95, 30), width=2)
    img_door.save(TEXTURE_DIR / "door_ivory.png")
    print("Created door_ivory.png")

    # 2. SACO DE PÃO / MANTIMENTOS DE PAPEL KRAFT (256x256)
    img_bag = Image.new("RGB", (256, 256), (165, 128, 92))
    draw = ImageDraw.Draw(img_bag)
    # Vincos e rugas no papel kraft
    for _ in range(40):
        y = random.randint(10, 240)
        draw.line([(random.randint(10, 60), y), (random.randint(180, 240), y + random.randint(-8, 8))], fill=(135, 100, 70), width=2)
    # Borda dobrada do saco de papel no topo
    draw.rectangle([0, 0, 256, 25], fill=(145, 110, 78))
    draw.line([(0, 25), (256, 25)], fill=(110, 80, 55), width=3)
    img_bag.save(TEXTURE_DIR / "grocery_bag.png")
    print("Created grocery_bag.png")

    # 3. QUADRO / ESPELHO VINTAGE NA PAREDE (256x256)
    img_picture = Image.new("RGB", (256, 256), (160, 125, 50)) # Moldura dourada envelhecida
    draw = ImageDraw.Draw(img_picture)
    draw.rectangle([15, 15, 241, 241], outline=(90, 70, 25), width=10)
    draw.rectangle([30, 30, 226, 226], fill=(55, 45, 38)) # Fundo escuro com pintura a óleo vintage
    # Pintura a óleo sutil de paisagem
    draw.ellipse([60, 60, 196, 150], fill=(95, 80, 65))
    draw.rectangle([30, 140, 226, 226], fill=(45, 40, 32))
    img_picture.save(TEXTURE_DIR / "wall_picture.png")
    print("Created wall_picture.png")

    # 4. TECIDO DA FRONHA DO TRAVESSEIRO (Lilás / Azul Acinzentado do Filme)
    img_pillow = Image.new("RGB", (256, 256), (126, 130, 162))
    draw = ImageDraw.Draw(img_pillow)
    # Dobras e vinco do tecido
    for y in range(20, 240, 30):
        draw.line([(20, y), (236, y + 10)], fill=(105, 110, 140), width=4)
        draw.line([(20, y + 5), (236, y + 15)], fill=(145, 150, 185), width=2)
    img_pillow.save(TEXTURE_DIR / "pillow_fabric.png")
    print("Created pillow_fabric.png")

    # 5. INTERFONE / TELEFONE DE PAREDE ANTIGO
    img_phone = Image.new("RGB", (128, 256), (180, 175, 165))
    draw = ImageDraw.Draw(img_phone)
    draw.rectangle([10, 10, 118, 246], outline=(80, 75, 70), width=4)
    # Botões e bocal do interfone
    for by in range(40, 140, 25):
        draw.rectangle([30, by, 98, by + 16], fill=(60, 58, 55))
    draw.ellipse([34, 170, 94, 230], fill=(40, 38, 36)) # Fone
    img_phone.save(TEXTURE_DIR / "wall_phone.png")
    print("Created wall_phone.png")

if __name__ == "__main__":
    generate_textures()
