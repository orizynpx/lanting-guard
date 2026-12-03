"""Placeholder intro / event illustrations (144x80 gameplay px) built from the game's own sprites.
Run from the project root: python3 tools/make_intro_placeholders.py
Replace the PNGs in assets/sprites/story/ with final art when it exists (same size)."""
from PIL import Image, ImageDraw
import random

W, H = 144, 80
OUT = "assets/sprites/story/"
OUTLINE = (34, 28, 26, 255)
DARK = (50, 43, 40, 255)
SKY_TOP = (18, 32, 32, 255)
SKY_LOW = (36, 82, 59, 255)
WATER = [(36, 34, 52, 255), (51, 57, 65, 255), (90, 78, 68, 255)]
FOAM = (139, 147, 175, 255)
SKIN = (187, 117, 71, 255)
SKIN_DARK = (113, 65, 59, 255)
HAIR = (34, 28, 26, 255)
WOOD = (219, 164, 99, 255)

def base(seed, horizon=34):
    random.seed(seed)
    img = Image.new("RGBA", (W, H), SKY_TOP)
    d = ImageDraw.Draw(img)
    for y in range(horizon):
        if y > horizon * 0.55:
            d.line([(0, y), (W, y)], fill=(26, 52, 44, 255) if y % 2 else SKY_TOP)
    # Forest band from the arena background.
    arena = Image.open("assets/sprites/arena/bg_arena.png").convert("RGBA")
    band = arena.crop((0, 10, 144, 40))
    img.alpha_composite(band, (0, horizon - 26))
    # River.
    for y in range(horizon + 4, H):
        c = WATER[min(2, (y - horizon) // 14)]
        d.line([(0, y), (W, y)], fill=c)
    for _ in range(26):
        x, y = random.randrange(W), random.randrange(horizon + 6, H)
        d.line([(x, y), (x + random.randint(2, 5), y)], fill=FOAM)
    return img

def sprite(path, frame=None, hframes=1):
    s = Image.open(path).convert("RGBA")
    if frame is not None:
        fw = s.width // hframes
        s = s.crop((frame * fw, 0, frame * fw + fw, s.height))
    return s.crop(s.getchannel("A").getbbox())

def person(shirt, hair=HAIR, hat=False, rod=False):
    """A 9x16 stand-in figure (outlined), facing right."""
    p = Image.new("RGBA", (14, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(p)
    d.rectangle([2, 1, 7, 6], fill=OUTLINE)          # head outline
    d.rectangle([3, 2, 6, 5], fill=SKIN)
    d.rectangle([3, 1, 6, 2], fill=hair)              # hair
    d.point([(6, 4)], fill=OUTLINE)                   # eye
    if hat:
        d.polygon([(0, 2), (4, -1), (9, 2)], fill=WOOD, outline=OUTLINE)
    d.rectangle([1, 7, 8, 13], fill=OUTLINE)          # body
    d.rectangle([2, 8, 7, 12], fill=shirt)
    d.rectangle([2, 13, 7, 17], fill=OUTLINE)         # legs
    d.rectangle([3, 13, 4, 16], fill=DARK)
    d.rectangle([5, 13, 6, 16], fill=DARK)
    d.point([(8, 10)], fill=SKIN)                     # hand
    if rod:
        d.line([(8, 10), (13, 3)], fill=WOOD)
    return p

def house(img, x, y, frame=0):
    h = sprite("assets/sprites/house.png", frame, 3)
    img.alpha_composite(h, (x, y))
    return h.size

def save(img, name):
    img.resize((W, H)).save(OUT + name)

# 1. Desa Pisung: Galih's rumah lanting on the river at dusk.
img = base(1)
house(img, 36, 4)
img.alpha_composite(person((91, 49, 56, 255)), (92, 52))
save(img, "intro_1_desa_pisung.png")

# 2. Fishing when floating trash crashes into the house.
img = base(2)
house(img, 10, 4)
img.alpha_composite(person((91, 49, 56, 255), rod=True), (70, 50))
d = ImageDraw.Draw(img)
d.line([(83, 53), (92, 68)], fill=FOAM)
for i, name in enumerate(["Kardus", "BotolPlastik", "BanMobil", "TongMinyak", "TrashBag"]):
    t = sprite("assets/sprites/trash/%s.png" % name)
    img.alpha_composite(t, (96 + (i % 3) * 14, 40 + (i // 3) * 14 + (i % 2) * 3))
for k in range(4):
    d.line([(88 - k * 3, 34 + k * 5), (84 - k * 3, 36 + k * 5)], fill=(254, 243, 192, 255))
save(img, "intro_2_sampah_datang.png")

# 3. The villagers of Desa Pisung repair the house.
img = base(3)
house(img, 36, 4)
d = ImageDraw.Draw(img)
for x0, y0 in [(52, 30), (70, 40), (60, 50)]:
    d.rectangle([x0, y0, x0 + 9, y0 + 2], fill=WOOD, outline=OUTLINE)
for i, shirt in enumerate([(51, 57, 65, 255), (142, 82, 82, 255), (121, 103, 85, 255), (186, 117, 106, 255)]):
    img.alpha_composite(person(shirt, hat=(i % 2 == 0)), (10 + i * 8 if i < 2 else 104 + (i - 2) * 14, 52 + (i % 2) * 3))
save(img, "intro_3_diperbaiki.png")

# 4. Setting out upstream with the jukung printer.
img = base(4)
house(img, 4, 4, 1)
for i, name in enumerate(["PataiParang", "SudurSumpit"]):
    j = sprite("assets/sprites/jukung/%s.png" % name)
    img.alpha_composite(j, (84 + i * 26, 46 + i * 10))
d = ImageDraw.Draw(img)
for k in range(5):
    d.line([(4 + k * 6, 74), (8 + k * 6, 74)], fill=FOAM)
d.polygon([(128, 20), (136, 24), (128, 28)], fill=(254, 243, 192, 255), outline=OUTLINE)
d.line([(112, 24), (128, 24)], fill=(254, 243, 192, 255))
save(img, "intro_4_berangkat.png")

# Generic event placeholder (events without their own art).
img = base(5)
d = ImageDraw.Draw(img)
img.alpha_composite(person((91, 49, 56, 255)), (64, 50))
d.rectangle([68, 30, 74, 42], fill=WOOD, outline=OUTLINE)
d.rectangle([70, 44, 72, 46], fill=WOOD, outline=OUTLINE)
save(img, "event_placeholder.png")
print("ok")
