"""Génère les sprites pixel art provisoires de Pond Warden.

Usage (depuis la racine du dépôt) :
    python3 tools/generate_sprites.py

Nécessite Pillow (pip install pillow). Les images sont écrites dans
assets/sprites/. Tu peux les remplacer par tes propres dessins en gardant
les mêmes noms de fichiers et les mêmes tailles.
"""
import os
import random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
os.makedirs(OUT, exist_ok=True)


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


T = (0, 0, 0, 0)


def new(w, h, fill=T):
    return Image.new("RGBA", (w, h), fill)


def px(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def rect(img, x, y, w, h, c):
    for j in range(y, y + h):
        for i in range(x, x + w):
            px(img, i, j, c)


def disc(img, cx, cy, r, c):
    for j in range(img.height):
        for i in range(img.width):
            if (i + 0.5 - cx) ** 2 + (j + 0.5 - cy) ** 2 <= r * r:
                px(img, i, j, c)


def speckle(img, colors, n, seed):
    rnd = random.Random(seed)
    for _ in range(n):
        px(img, rnd.randrange(img.width), rnd.randrange(img.height), rnd.choice(colors))


def save(img, name):
    img.save(os.path.join(OUT, name + ".png"))


# ---------------------------------------------------------------- terrain
for v in range(3):
    g = new(16, 16, hexc("5a9e3c"))
    speckle(g, [hexc("4e8f33"), hexc("67ad45"), hexc("4e8f33")], 26, 10 + v)
    rnd = random.Random(50 + v)
    for _ in range(3):  # petites touffes d'herbe
        x, y = rnd.randrange(1, 15), rnd.randrange(2, 15)
        px(g, x, y, hexc("74bb50"))
        px(g, x, y - 1, hexc("74bb50"))
    if v == 2:  # une fleur
        px(g, 7, 7, hexc("f2e27a"))
        px(g, 11, 12, hexc("e98bb8"))
    save(g, "grass_%d" % v)

bank = new(16, 16, hexc("c9a66b"))
speckle(bank, [hexc("b8945a"), hexc("d8b87e"), hexc("a98650")], 40, 3)
save(bank, "bank")

path = new(16, 16, hexc("a87a4a"))
speckle(path, [hexc("97693c"), hexc("b98b58"), hexc("8a5f35")], 40, 4)
save(path, "path")

water = new(16, 16, hexc("2c6496"))
speckle(water, [hexc("285b8a"), hexc("336fa5")], 30, 5)
px(water, 4, 5, hexc("4d8cc2"))
px(water, 5, 5, hexc("4d8cc2"))
px(water, 11, 11, hexc("4d8cc2"))
px(water, 12, 11, hexc("4d8cc2"))
save(water, "water")

shallow = new(16, 16, hexc("3f86b8"))
speckle(shallow, [hexc("3a7cac"), hexc("4b93c4")], 30, 6)
px(shallow, 8, 3, hexc("7fb8dd"))
px(shallow, 9, 3, hexc("7fb8dd"))
save(shallow, "water_shallow")

# ---------------------------------------------------------------- décor
tree = new(16, 16)
disc(tree, 8.5, 10, 6, (20, 50, 20, 90))            # ombre
disc(tree, 8, 8, 6.5, hexc("2f6b2a"))
disc(tree, 7, 7, 5, hexc("3f8a35"))
disc(tree, 6, 6, 2.5, hexc("5aa84a"))
speckle(tree, [hexc("2f6b2a")], 0, 7)
save(tree, "tree")

# Ponton : orienté vers le HAUT (l'eau est au-dessus). Le jeu le tourne.
ponton = new(16, 16)
for j in range(0, 16):
    c = hexc("8a5a2e") if j % 4 == 3 else hexc("a8743f")
    rect(ponton, 3, j, 10, 1, c)
rect(ponton, 3, 0, 1, 16, hexc("6e4522"))
rect(ponton, 12, 0, 1, 16, hexc("6e4522"))
for (x, y) in [(3, 0), (12, 0), (3, 15), (12, 15)]:
    px(ponton, x, y, hexc("4a2e16"))
save(ponton, "ponton")

# Accueil : 48 x 32 (3 x 2 cases)
acc = new(48, 32)
rect(acc, 2, 4, 44, 26, hexc("7a2e24"))             # toit (ombre)
rect(acc, 2, 2, 44, 24, hexc("b0423a"))             # toit
for j in range(3, 26, 3):
    rect(acc, 2, j, 44, 1, hexc("98362f"))
rect(acc, 2, 13, 44, 2, hexc("7a2e24"))             # faîtage
rect(acc, 6, 26, 36, 5, hexc("c8b089"))             # façade
rect(acc, 21, 26, 6, 5, hexc("5a3a1e"))             # porte
rect(acc, 10, 27, 5, 3, hexc("8cc3e0"))             # fenêtres
rect(acc, 33, 27, 5, 3, hexc("8cc3e0"))
rect(acc, 14, 0, 20, 7, hexc("e8dcc0"))             # panneau
rect(acc, 14, 6, 20, 1, hexc("8a5a2e"))
for i, x in enumerate(range(16, 32, 2)):            # « écriture »
    rect(acc, x, 2, 1, 3, hexc("5a3a1e"))
save(acc, "accueil")

plant = new(16, 16)
disc(plant, 5, 5, 3.2, hexc("3d8f3a"))
disc(plant, 11, 10, 3.6, hexc("4fa346"))
disc(plant, 4, 12, 2.4, hexc("3d8f3a"))
px(plant, 5, 5, hexc("2c6496"))
px(plant, 6, 5, hexc("2c6496"))
px(plant, 11, 10, hexc("2c6496"))
px(plant, 12, 10, hexc("2c6496"))
disc(plant, 11.5, 9.5, 1.3, hexc("f2a6c8"))
px(plant, 11, 9, hexc("fff0f6"))
save(plant, "plant")

aer = new(16, 16)
for (x, y, r) in [(8, 8, 3.3), (4, 5, 1.3), (12, 5, 1.0), (11, 12, 1.4), (4, 11, 1.0)]:
    disc(aer, x, y, r, hexc("cfe8f6"))
disc(aer, 8, 8, 2.0, hexc("8fc4e4"))
px(aer, 8, 8, hexc("ffffff"))
save(aer, "aerator")

# ---------------------------------------------------------------- pêcheurs (8 x 12, vus du dessus)
for i, (shirt, hat) in enumerate([("3f6fb5", "c94a3a"), ("6a9a3a", "e0c24a"), ("b5653f", "3a4f7a"), ("8a5ab0", "e8e0d0")]):
    f = new(8, 12)
    disc(f, 4, 9.5, 3, (20, 40, 20, 80))          # ombre
    rect(f, 1, 4, 6, 6, hexc(shirt))              # corps
    rect(f, 1, 9, 6, 1, hexc("2a2a2a"))
    rect(f, 0, 5, 1, 3, hexc("f0c8a0"))           # bras
    rect(f, 7, 5, 1, 3, hexc("f0c8a0"))
    disc(f, 4, 3, 2.6, hexc("f0c8a0"))           # tête
    disc(f, 4, 2.5, 2.6, hexc(hat))               # chapeau
    rect(f, 1, 3, 6, 1, hexc(hat))
    rect(f, 2, 10, 1, 2, hexc("3a3a5a"))          # jambes
    rect(f, 5, 10, 1, 2, hexc("3a3a5a"))
    save(f, "fisher_%d" % i)

# ---------------------------------------------------------------- poissons (vus du dessus, tête à droite)
def fish(name, w, h, body, belly, fin, stripes=None):
    f = new(w, h)
    cy = (h - 1) / 2
    for i in range(w - 3):
        t = i / (w - 3)
        half = max(0.6, (h / 2) * (1 - (2 * t - 1.1) ** 2))
        for j in range(h):
            if abs(j - cy) <= half:
                px(f, i + 3, j, body)
    rect(f, 3, int(cy), w - 4, 1, belly)
    # queue
    for j in range(h):
        if abs(j - cy) >= 0.5:
            px(f, 0, j, fin)
    px(f, 1, int(cy), fin)
    px(f, 2, int(cy), fin)
    px(f, 1, int(cy) - 1, fin)
    px(f, 1, int(cy) + 1, fin)
    if stripes:
        for x in stripes:
            for j in range(h):
                if f.getpixel((x, j))[3] > 0:
                    px(f, x, j, hexc("2f4a20"))
    px(f, w - 2, int(cy) - 1, hexc("111111"))      # œil
    save(f, "fish_" + name)


fish("gardon", 9, 5, hexc("b8c4c8"), hexc("dfe6e8"), hexc("c8504a"))
fish("tanche", 10, 5, hexc("5f7a3a"), hexc("7d9a50"), hexc("4a6030"))
fish("perche", 10, 5, hexc("8aa83a"), hexc("c8d070"), hexc("d8603a"), stripes=[5, 7])
fish("carpe", 14, 7, hexc("b8873a"), hexc("d8aa58"), hexc("8a5a2a"))

# ---------------------------------------------------------------- icônes 16 x 16
def icon(name, draw):
    i = new(16, 16)
    draw(i)
    save(i, "icon_" + name)


def ic_observe(i):
    for k in range(9):  # flèche de souris
        rect(i, 3, 2 + k, 1 + k // 1 if k < 7 else 0, 1, hexc("ffffff"))
    for k in range(7):
        rect(i, 3, 2 + k, k + 1, 1, hexc("ffffff"))
    rect(i, 6, 9, 2, 4, hexc("ffffff"))
    px(i, 3, 9, hexc("ffffff"))


def ic_dig(i):  # pelle
    for k in range(8):
        px(i, 3 + k, 3 + k, hexc("a8743f"))
        px(i, 4 + k, 3 + k, hexc("8a5a2e"))
    disc(i, 12.5, 12.5, 3, hexc("c8d0d8"))
    rect(i, 2, 2, 3, 1, hexc("a8743f"))


def ic_fill(i):  # tas de terre
    disc(i, 8, 13, 6, hexc("8a5f35"))
    disc(i, 8, 12, 4, hexc("a87a4a"))
    rect(i, 0, 14, 16, 2, T)
    rect(i, 7, 2, 2, 6, hexc("ffffff"))  # flèche vers le bas
    rect(i, 5, 6, 6, 1, hexc("ffffff"))
    rect(i, 6, 7, 4, 1, hexc("ffffff"))


def ic_ponton(i):
    p = Image.open(os.path.join(OUT, "ponton.png"))
    i.paste(p, (0, 0), p)
    rect(i, 0, 0, 16, 5, hexc("3f86b8"))


def ic_plant(i):
    p = Image.open(os.path.join(OUT, "plant.png"))
    rect(i, 1, 1, 14, 14, hexc("2c6496"))
    i.paste(p, (0, 0), p)


def ic_aer(i):
    p = Image.open(os.path.join(OUT, "aerator.png"))
    rect(i, 1, 1, 14, 14, hexc("2c6496"))
    i.paste(p, (0, 0), p)


def ic_demolish(i):
    for k in range(10):
        for d in (0, 1):
            px(i, 3 + k + d, 3 + k, hexc("e05a4a"))
            px(i, 12 - k + d, 3 + k, hexc("e05a4a"))


def ic_coin(i):
    disc(i, 8, 8, 6, hexc("c99a2e"))
    disc(i, 8, 8, 4.5, hexc("f0c94a"))
    rect(i, 7, 5, 2, 6, hexc("c99a2e"))


def ic_health(i):  # goutte
    disc(i, 8, 10, 4.5, hexc("4fc06a"))
    for k in range(6):
        rect(i, 8 - k // 2, 2 + k, 1 + (k // 2) * 2, 1, hexc("4fc06a"))
    px(i, 6, 9, hexc("b8f0c4"))
    px(i, 6, 10, hexc("b8f0c4"))


def ic_star(i):
    pts = [(8, 1), (10, 6), (15, 6), (11, 9), (13, 15), (8, 11), (3, 15), (5, 9), (1, 6), (6, 6)]
    from PIL import ImageDraw
    ImageDraw.Draw(i).polygon(pts, fill=hexc("f0c94a"))


def ic_person(i):
    disc(i, 8, 5, 3, hexc("f0a080"))
    disc(i, 8, 14, 6, hexc("f0a080"))
    rect(i, 0, 15, 16, 1, T)


def ic_fish(i):
    p = Image.open(os.path.join(OUT, "fish_carpe.png"))
    i.paste(p, (1, 4), p)


def ic_manage(i):  # carnet
    rect(i, 3, 2, 10, 12, hexc("e8dcc0"))
    rect(i, 3, 2, 2, 12, hexc("b0423a"))
    for y in (5, 8, 11):
        rect(i, 6, y, 5, 1, hexc("8a7a60"))


for n, d in [("observe", ic_observe), ("dig", ic_dig), ("fill", ic_fill), ("ponton", ic_ponton),
             ("plant", ic_plant), ("aerator", ic_aer), ("demolish", ic_demolish), ("coin", ic_coin),
             ("health", ic_health), ("star", ic_star), ("person", ic_person), ("fish", ic_fish),
             ("manage", ic_manage)]:
    icon(n, d)

print("Sprites générés dans", os.path.abspath(OUT))
