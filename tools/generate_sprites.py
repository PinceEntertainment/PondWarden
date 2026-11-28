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


# ---------------------------------------------------------------- terrain (cases de 8 x 8)
for v in range(3):
    g = new(8, 8, hexc("4a8834"))
    speckle(g, [hexc("407a2c"), hexc("55953c"), hexc("407a2c")], 7, 10 + v)
    rnd = random.Random(50 + v)
    x, y = rnd.randrange(1, 7), rnd.randrange(2, 7)
    px(g, x, y, hexc("62a346"))
    px(g, x, y - 1, hexc("62a346"))
    if v == 2:  # une fleur
        px(g, 5, 2, hexc("f2e27a") if v == 2 else hexc("e98bb8"))
    save(g, "grass_%d" % v)

bank = new(8, 8, hexc("b39260"))
speckle(bank, [hexc("a28252"), hexc("c2a272"), hexc("957548")], 10, 3)
save(bank, "bank")

path = new(8, 8, hexc("957046"))
speckle(path, [hexc("85613a"), hexc("a37e52"), hexc("795632")], 10, 4)
save(path, "path")

water = new(8, 8, hexc("2c6496"))
speckle(water, [hexc("285b8a"), hexc("336fa5")], 8, 5)
save(water, "water")

shallow = new(8, 8, hexc("3f86b8"))
speckle(shallow, [hexc("3a7cac"), hexc("4b93c4")], 8, 6)
save(shallow, "water_shallow")

water_deep = new(8, 8, hexc("235683"))
speckle(water_deep, [hexc("1f4e78"), hexc("285e8e")], 8, 15)
save(water_deep, "water_deep")

lush = new(8, 8, hexc("407c2e"))
speckle(lush, [hexc("387028"), hexc("4b8a37"), hexc("336824")], 10, 16)
px(lush, 2, 5, hexc("5a9a3f"))
px(lush, 2, 4, hexc("5a9a3f"))
px(lush, 6, 2, hexc("5a9a3f"))
save(lush, "grass_lush")

# ---------------------------------------------------------------- décor
# Un arbre occupe 6 x 6 cases (24 x 24 pixels)
tree = new(24, 24)
disc(tree, 13, 14.5, 9.5, (20, 50, 20, 90))         # ombre
disc(tree, 12, 12, 10, hexc("265a25"))
disc(tree, 10.5, 10.5, 8, hexc("33722e"))
disc(tree, 15, 9, 4, hexc("33722e"))
disc(tree, 8.5, 8, 3.5, hexc("4a8e3e"))
disc(tree, 14, 7, 2, hexc("4a8e3e"))
speckle(tree, [], 0, 7)
for (x, y) in [(6, 13), (11, 16), (16, 13), (9, 5)]:
    px(tree, x, y, hexc("265a25"))
save(tree, "tree")

# Buisson : 12 x 12 (3 x 3 cases)
bush = new(12, 12)
disc(bush, 6.5, 7.5, 5, (20, 50, 20, 90))
disc(bush, 6, 6, 5, hexc("2c5e26"))
disc(bush, 5, 5, 3.5, hexc("3b7a32"))
disc(bush, 4, 4, 1.5, hexc("519341"))
px(bush, 8, 4, hexc("d84a5a"))   # quelques baies
px(bush, 3, 8, hexc("d84a5a"))
save(bush, "bush")

# Roseaux : touffes de 6 x 9, deux variantes
for v in range(2):
    r = new(6, 9)
    rnd = random.Random(30 + v)
    for k in range(4):
        x = 1 + k + rnd.randrange(0, 1)
        h = rnd.randrange(4, 8)
        for j in range(h):
            px(r, x, 8 - j, hexc("5d8a3a") if j < h - 2 else hexc("7fae4c"))
        if rnd.random() < 0.6:
            px(r, x, 8 - h, hexc("6b4a2a"))      # massette
            px(r, x, 7 - h, hexc("6b4a2a"))
    save(r, "reeds_%d" % v)

# Ponton : 8 x 24, orienté vers le HAUT. Le bas touche la berge, le reste
# avance sur l'eau. Le jeu le tourne vers l'eau.
ponton = new(8, 24)
for j in range(0, 24):
    c = hexc("8a5a2e") if j % 3 == 2 else hexc("a8743f")
    rect(ponton, 1, j, 6, 1, c)
rect(ponton, 1, 0, 1, 24, hexc("6e4522"))
rect(ponton, 6, 0, 1, 24, hexc("6e4522"))
for (x, y) in [(0, 1), (7, 1), (0, 11), (7, 11)]:   # pieux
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

plant = new(8, 8)
disc(plant, 3, 3, 2.2, hexc("3d8f3a"))
disc(plant, 5.5, 5.5, 2.2, hexc("4fa346"))
px(plant, 3, 3, hexc("2c6496"))
px(plant, 6, 5, hexc("2c6496"))
px(plant, 5, 5, hexc("f2a6c8"))
px(plant, 5, 4, hexc("fff0f6"))
save(plant, "plant")

aer = new(8, 8)
disc(aer, 4, 4, 2.2, hexc("cfe8f6"))
disc(aer, 4, 4, 1.2, hexc("8fc4e4"))
px(aer, 1, 1, hexc("cfe8f6"))
px(aer, 6, 6, hexc("cfe8f6"))
save(aer, "aerator")

# Les pêcheurs sont dessinés directement par le jeu, pièce par pièce (scripts/look.gd).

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
fish("rotengle", 9, 5, hexc("c0b890"), hexc("e6dfc0"), hexc("d8402a"))
fish("ablette", 8, 3, hexc("c8d4dc"), hexc("eef2f4"), hexc("a8b4bc"))
fish("breme", 12, 7, hexc("8a8a70"), hexc("b8b498"), hexc("5a5a48"))
fish("carassin", 10, 6, hexc("c09a40"), hexc("dcc070"), hexc("8a6a2a"))
fish("esturgeon", 16, 5, hexc("6a7078"), hexc("c8ccd0"), hexc("4a5058"))
fish("truite", 11, 5, hexc("7a8a70"), hexc("e8a0a0"), hexc("5a6a50"))
fish("brochet", 15, 5, hexc("6a8a3a"), hexc("d0d8a0"), hexc("4a6a2a"))
fish("sandre", 13, 5, hexc("8a9a8a"), hexc("d8e0d8"), hexc("5a6a5a"), stripes=[5, 8])
fish("blackbass", 12, 6, hexc("5a7a3a"), hexc("c8d0a0"), hexc("3a5a2a"))
fish("silure", 16, 6, hexc("4a4a4a"), hexc("8a8a80"), hexc("2a2a2a"))
fish("anguille", 16, 3, hexc("5a5030"), hexc("a09a70"), hexc("3a3420"))

# ---------------------------------------------------------------- commerces et confort
# Banc : 12 x 4 (3 x 1 cases)
bench = new(12, 4)
rect(bench, 0, 0, 12, 2, hexc("a8743f"))
rect(bench, 0, 1, 12, 1, hexc("8a5a2e"))
rect(bench, 1, 2, 1, 2, hexc("4a2e16"))
rect(bench, 10, 2, 1, 2, hexc("4a2e16"))
save(bench, "bench")

# Poubelle : 8 x 8 (2 x 2 cases)
binimg = new(8, 8)
disc(binimg, 4, 5, 3.2, (20, 40, 20, 80))
rect(binimg, 1, 2, 6, 5, hexc("4a6a3a"))
rect(binimg, 1, 1, 6, 1, hexc("6a8a5a"))
rect(binimg, 3, 0, 2, 1, hexc("6a8a5a"))
rect(binimg, 2, 3, 1, 3, hexc("3a5a2a"))
rect(binimg, 5, 3, 1, 3, hexc("3a5a2a"))
save(binimg, "bin")

# Boutique d'appâts : 16 x 16 (4 x 4 cases)
shop = new(16, 16)
rect(shop, 1, 3, 14, 12, hexc("5a6a7a"))           # toit gris-bleu
for j in range(3, 15, 2):
    rect(shop, 1, j, 14, 1, hexc("4a5a6a"))
rect(shop, 2, 12, 12, 4, hexc("d8c8a0"))           # façade
rect(shop, 6, 12, 4, 4, hexc("5a3a1e"))
rect(shop, 0, 11, 16, 2, hexc("e8e0d0"))           # auvent rayé
for i in range(0, 16, 4):
    rect(shop, i, 11, 2, 2, hexc("3a7ab8"))
rect(shop, 4, 0, 8, 3, hexc("e8dcc0"))             # enseigne poisson
rect(shop, 6, 1, 4, 1, hexc("3a7ab8"))
save(shop, "boutique")

# Buvette : 24 x 16 (6 x 4 cases), avec terrasse
bar = new(24, 16)
rect(bar, 1, 1, 14, 11, hexc("2f7a5a"))            # toit vert
for j in range(1, 12, 2):
    rect(bar, 1, j, 14, 1, hexc("276a4c"))
rect(bar, 2, 11, 12, 5, hexc("e0cfa8"))
rect(bar, 5, 12, 6, 2, hexc("8cc3e0"))             # comptoir
rect(bar, 0, 10, 16, 2, hexc("f0f0e0"))
for i in range(0, 16, 4):
    rect(bar, i, 10, 2, 2, hexc("d84a3a"))
for (x, y) in [(18, 4), (19, 11)]:                 # tables avec parasol
    disc(bar, x + 1.5, y + 1.5, 3.2, hexc("e8c84a"))
    disc(bar, x + 1.5, y + 1.5, 1.2, hexc("d84a3a"))
save(bar, "buvette")

# Petites étoiles pour les avis (7 x 7)
for name, col in [("star_full", "f0c94a"), ("star_empty", "4a5260")]:
    st = new(7, 7)
    from PIL import ImageDraw
    ImageDraw.Draw(st).polygon([(3, 0), (4, 2), (6, 2), (5, 4), (6, 6), (3, 5), (0, 6), (1, 4), (0, 2), (2, 2)],
                               fill=hexc(col))
    save(st, name)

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
    p = Image.open(os.path.join(OUT, "ponton.png")).crop((0, 0, 8, 16))
    rect(i, 1, 0, 14, 12, hexc("3f86b8"))
    rect(i, 1, 12, 14, 4, hexc("c9a66b"))
    i.paste(p, (4, 0), p)


def ic_plant(i):
    p = Image.open(os.path.join(OUT, "plant.png")).resize((16, 16), Image.NEAREST)
    rect(i, 1, 1, 14, 14, hexc("2c6496"))
    i.paste(p, (0, 0), p)


def ic_aer(i):
    p = Image.open(os.path.join(OUT, "aerator.png")).resize((16, 16), Image.NEAREST)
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



def ic_from(name, scale=1):
    def f(i):
        p = Image.open(os.path.join(OUT, name + ".png"))
        if scale != 1:
            p = p.resize((p.width * scale, p.height * scale), Image.NEAREST)
        p.thumbnail((16, 16), Image.NEAREST)
        i.paste(p, ((16 - p.width) // 2, (16 - p.height) // 2), p)
    return f


def ic_finance(i):
    rect(i, 2, 3, 12, 10, hexc("e8dcc0"))
    rect(i, 2, 3, 12, 2, hexc("3a7ab8"))
    for k, h in enumerate([3, 5, 4, 7]):
        rect(i, 4 + k * 2 + k // 2, 12 - h, 2, h, hexc("4fa346"))


def ic_reviews(i):
    rect(i, 1, 2, 14, 9, hexc("f0f0e8"))
    rect(i, 3, 11, 3, 2, hexc("f0f0e8"))
    for x in (3, 7, 11):
        rect(i, x, 5, 2, 2, hexc("f0c94a"))

def ic_clean(i):  # sac poubelle et pince
    disc(i, 7, 10, 4.5, hexc("3a3f44"))
    rect(i, 6, 4, 3, 2, hexc("3a3f44"))
    rect(i, 5, 3, 5, 1, hexc("d8c84a"))
    px(i, 5, 9, hexc("5a6066"))
    px(i, 6, 8, hexc("5a6066"))
    for k in range(6):
        px(i, 12, 3 + k, hexc("a8743f"))
    px(i, 11, 9, hexc("c8c8c8"))
    px(i, 13, 9, hexc("c8c8c8"))


for n, d in [("observe", ic_observe), ("clean", ic_clean), ("dig", ic_dig), ("fill", ic_fill), ("ponton", ic_ponton),
             ("plant", ic_plant), ("aerator", ic_aer), ("demolish", ic_demolish), ("coin", ic_coin),
             ("health", ic_health), ("star", ic_star), ("person", ic_person), ("fish", ic_fish),
             ("manage", ic_manage), ("bench", ic_from("bench")), ("bin", ic_from("bin", 2)),
             ("boutique", ic_from("boutique")), ("buvette", ic_from("buvette")), ("finance", ic_finance),
             ("reviews", ic_reviews)]:
    icon(n, d)

print("Sprites générés dans", os.path.abspath(OUT))
