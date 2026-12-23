# -*- coding: utf-8 -*-
"""生成符合五氏族设定的 32×32 像素 UI 图标（青棘绿 / 荒野绿 / 岩山土黄 / 寒霜青）。"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "art" / "ui"
PROPS = ROOT / "assets" / "art" / "props"


def new_img(size=32):
    return Image.new("RGBA", (size, size), (0, 0, 0, 0))


def put(img, x, y, rgba):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), rgba)


def fill_rect(img, x0, y0, x1, y1, rgba):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(img, x, y, rgba)


def draw_sword():
    """青棘长剑：翠绿刃 + 青铜护手。"""
    im = new_img()
    blade = (180, 230, 190, 255)
    edge = (90, 160, 110, 255)
    guard = (170, 130, 60, 255)
    grip = (70, 50, 35, 255)
    thorn = (50, 120, 70, 255)
    # blade
    for y in range(3, 22):
        w = 1 if y < 6 else 2
        fill_rect(im, 15 - w, y, 16 + w, y, blade if y % 2 == 0 else edge)
    # tip
    put(im, 15, 2, blade)
    put(im, 16, 2, blade)
    # guard
    fill_rect(im, 10, 21, 21, 23, guard)
    put(im, 9, 22, thorn)
    put(im, 22, 22, thorn)
    # grip + pommel
    fill_rect(im, 14, 24, 17, 28, grip)
    fill_rect(im, 13, 29, 18, 30, guard)
    return im


def draw_dagger():
    """荒野双匕：交叉短刃，草木绿。"""
    im = new_img()
    blade = (160, 210, 120, 255)
    edge = (80, 130, 70, 255)
    grip = (90, 70, 40, 255)

    def one(ox, oy, flip):
        for i in range(12):
            x = ox + (i if not flip else -i)
            y = oy + i
            put(im, x, y, blade)
            put(im, x + (1 if not flip else -1), y, edge)
        fill_rect(im, ox + (10 if not flip else -12), oy + 10, ox + (13 if not flip else -9), oy + 13, grip)

    one(8, 6, False)
    one(23, 6, True)
    return im


def draw_axe():
    """岩山巨斧：土黄厚刃 + 深褐柄。"""
    im = new_img()
    head = (210, 170, 95, 255)
    shade = (150, 100, 50, 255)
    haft = (80, 55, 35, 255)
    # haft
    fill_rect(im, 14, 8, 17, 28, haft)
    # axe head
    fill_rect(im, 6, 6, 18, 14, head)
    fill_rect(im, 6, 8, 10, 12, shade)
    for y in range(6, 15):
        put(im, 5, y, shade)
    fill_rect(im, 15, 5, 20, 8, head)
    return im


def draw_chest_closed(frost=False):
    """骑士氏族宝箱：青铜/寒霜变体，单帧 16×16。"""
    im = new_img(16)
    if frost:
        body = (90, 130, 170, 255)
        band = (200, 220, 235, 255)
        lock = (160, 200, 230, 255)
        shade = (50, 80, 110, 255)
    else:
        body = (70, 110, 65, 255)  # 青棘青铜绿木
        band = (190, 150, 70, 255)
        lock = (220, 180, 80, 255)
        shade = (40, 70, 45, 255)
    fill_rect(im, 2, 5, 13, 13, body)
    fill_rect(im, 2, 5, 13, 7, shade)
    fill_rect(im, 2, 9, 13, 10, band)
    fill_rect(im, 7, 8, 9, 11, lock)
    put(im, 3, 6, (255, 255, 255, 180))
    return im


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    PROPS.mkdir(parents=True, exist_ok=True)
    draw_sword().save(OUT / "icon_weapon_sword.png")
    draw_dagger().save(OUT / "icon_weapon_dagger.png")
    draw_axe().save(OUT / "icon_weapon_axe.png")
    # 宝箱单帧变体（供 Atlas / 直接用）
    draw_chest_closed(False).save(PROPS / "chest_thorn.png")
    draw_chest_closed(True).save(PROPS / "chest_frost.png")
    print("OK wrote weapon icons + chest_thorn/frost")


if __name__ == "__main__":
    main()
