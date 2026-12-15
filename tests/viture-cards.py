#!/usr/bin/env python3
"""Test cards for VITURE glasses: viture-2d.png (fit + diopter), viture-3d.png (full SBS: per-eye diopter + axis),
viture-umbre.png (shadow gradients: even stripes = every level reaches the glasses)."""
import math
import os

from PIL import Image, ImageDraw, ImageFont

D = os.path.dirname(os.path.abspath(__file__))
W, H = 1920, 1080
WHITE, GREY = (255, 255, 255), (190, 190, 190)
CX, CY = W // 2, 740  # nonius centre in the 3D card


def font(px, bold=False):
    return ImageFont.truetype('/usr/share/fonts/noto/NotoSans-%s.ttf' % ('Bold' if bold else 'Regular'), px)


def text(d, y, s, px, fill=GREY, bold=False, cx=CX):
    d.text((cx, y), s, font=font(px, bold), fill=fill, anchor='mt')
    return y + round(px * 1.5)


def frame(d, ox):
    d.rectangle((ox, 0, ox + W - 1, H - 1), outline=WHITE)
    f = font(13)
    for x, y, s, a in ((8, 6, 'stânga sus', 'la'), (W - 8, 6, 'dreapta sus', 'ra'),
                       (8, H - 6, 'stânga jos', 'ld'), (W - 8, H - 6, 'dreapta jos', 'rd')):
        d.text((ox + x, y), s, font=f, fill=GREY, anchor=a)


def sizes(d, y, cx):
    for px in (9, 10, 11, 12, 14, 16, 20):
        y = text(d, y, '%d px · Rândul acesta trebuie citit fără efort 0123456789' % px, px, WHITE, cx=cx)
    return y


def patches(img, d, y):
    x0 = CX - 360
    for k, on in enumerate((lambda x, y: (x + y) % 2, lambda x, y: y % 2, lambda x, y: x % 2)):
        for y1 in range(120):
            for x1 in range(120):
                if on(x1, y1):
                    img.putpixel((x0 + k * 150 + x1, y + y1), WHITE)
    sx, sy = CX + 230, y + 60
    for deg in range(0, 180, 10):
        dx, dy = 110 * math.cos(math.radians(deg)), 110 * math.sin(math.radians(deg))
        d.line((sx - dx, sy - dy, sx + dx, sy + dy), fill=WHITE, width=2)


def card2d():
    img = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(img)
    frame(d, 0)
    y = text(d, 130, 'Reglaj ochelari · imagine normală', 34, WHITE, True)
    y = text(d, y + 10, '1. Pernuțe și brațe: chenarul alb subțire trebuie să se vadă pe toate cele 4 margini.', 20)
    y = text(d, y, '2. Închide ochiul drept și rotește rotița stângă până se vede clar cel mai mic rând. Apoi invers.', 20)
    y = text(d, y, 'Oprește-te la prima poziție în care e clar, nu mai departe: altfel obosesc ochii.', 20)
    y = sizes(d, y + 20, CX)
    patches(img, d, y + 50)
    text(d, y + 330, 'Pătratele trebuie să pară gri uniform. Dacă în stea unele direcții par mai negre, e astigmatism: rotițele nu îl corectează.', 20)
    return img


def card3d():
    img = Image.new('RGB', (2 * W, H))
    d = ImageDraw.Draw(img)
    for eye, ox in (('L', 0), ('R', W)):
        frame(d, ox)
        c = CX + ox
        y = text(d, 50, 'Test ochi · mod 3D', 34, WHITE, True, c)
        y = text(d, y + 10, 'Ține L1 apăsat ca ochelarii să treacă în 3D. Ține ambii ochi deschiși.', 20, cx=c)
        y = text(d, y, 'Închide ochiul stâng: blocul STÂNG trebuie să dispară. Fiecare rotiță clarifică doar blocul ochiului ei.', 20, cx=c)
        bx = ox + (480 if eye == 'L' else 1440)
        text(d, 230, 'OCHIUL STÂNG' if eye == 'L' else 'OCHIUL DREPT', 28, WHITE, True, bx)
        sizes(d, 290, bx)
        d.rectangle((c - 105, CY - 105, c + 105, CY + 105), outline=GREY)  # seen by both eyes: holds fusion
        if eye == 'L':  # upper and left halves of the cross, plus the scale
            d.rectangle((c - 1, CY - 90, c, CY - 8), fill=WHITE)
            d.rectangle((c - 90, CY - 1, c - 8, CY), fill=WHITE)
            for i in range(-10, 11):
                d.rectangle((c + 10 * i, 872 if i % 5 == 0 else 880, c + 10 * i + 1, 892), fill=WHITE)
                if i % 5 == 0:
                    d.text((c + 10 * i + 1, 852), str(i), font=font(14), fill=WHITE, anchor='mt')
        else:  # lower and right halves of the cross, plus the arrow
            d.rectangle((c - 1, CY + 8, c, CY + 90), fill=WHITE)
            d.rectangle((c + 8, CY - 1, c + 90, CY), fill=WHITE)
            d.polygon(((c, 898), (c - 9, 916), (c + 10, 916)), fill=WHITE)
            d.rectangle((c - 1, 916, c + 1, 935), fill=WHITE)
        y = text(d, 960, 'Axis: apasă L1 de 3 ori, apoi L+ sau L- până când crucea e dreaptă și săgeata arată spre 0.', 20, cx=c)
        text(d, y, 'Dacă linia orizontală are o treaptă (o jumătate mai sus), imaginile sunt decalate pe verticală: asta nu e de la axis.', 18, cx=c)
    return img


def gradient(img, y, h, top):
    for x in range(W):
        v = x * (top + 1) // W
        img.paste((v, v, v), (x, y, x + 1, y + h))


def cardshadows():
    img = Image.new('RGB', (W, H))
    d = ImageDraw.Draw(img)
    y = text(d, 60, 'Umbre: dungile din benzile de jos trebuie să fie toate la fel de late', 30, cx=W // 2)
    text(d, y, 'dungi duble sau sărite = nuanțe pierdute pe drum', 24, cx=W // 2)
    gradient(img, 260, 300, 47)
    gradient(img, 640, 300, 255)
    return img


if __name__ == '__main__':
    a, b, c = card2d(), card3d(), cardshadows()
    assert a.size == (W, H) and b.size == (2 * W, H)
    # left eye gets the upper cross arm only, right eye the lower one
    assert b.getpixel((CX, CY - 50)) == WHITE and b.getpixel((W + CX, CY - 50)) == (0, 0, 0)
    assert b.getpixel((CX, CY + 50)) == (0, 0, 0) and b.getpixel((W + CX, CY + 50)) == WHITE
    a.save(os.path.join(D, 'viture-2d.png'))
    b.save(os.path.join(D, 'viture-3d.png'))
    # 48 dark levels, one stripe each, all equally wide (40 px)
    row = [c.getpixel((x, 400))[0] for x in range(W)]
    assert sorted(set(row)) == list(range(48)) and all(row.count(v) == 40 for v in range(48))
    c.save(os.path.join(D, 'viture-umbre.png'))
