"""Draws pixel-art frames of the user's dog, studied from a side photo, a top-down
video and a front-facing photo.

Him: slim, long-legged Indian street-dog build; black head with a white blaze that
widens into a white, grey-freckled muzzle; big black nose; amber droopy eyes; black
floppy ears with folded tips; white neck and chest; black saddle that runs down the
side; separate black rump patch; thin white sickle tail; white speckled legs.

Output: ../Resources/frames/*.png (96x96, dog facing right), art/preview_sheet.png, art/preview.gif
Run from the repo:  .venv/bin/python art/make_dog.py   (setup: see README, "Regenerating the art")
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw

N = 48          # pixel-art canvas size
SCALE = 2       # 48 * 2 = 96 px frames
C = {
    "B": (26, 26, 28, 255),     # black fur
    "H": (70, 68, 74, 255),     # black fur, lit edge
    "W": (245, 240, 231, 255),  # white fur
    "S": (206, 198, 186, 255),  # white fur, shadow
    "F": (196, 190, 184, 255),  # far legs (in shadow)
    "G": (128, 124, 122, 255),  # freckles / speckles
    "N": (12, 12, 12, 255),     # nose
    "n": (90, 90, 96, 255),     # nose shine
    "E": (200, 128, 48, 255),   # amber eye
    "P": (20, 14, 10, 255),     # pupil
    "T": (234, 122, 132, 255),  # tongue
    "O": (14, 14, 16, 255),     # outline
    "Z": (120, 160, 235, 255),  # sleep z's
}
BLANK = (0, 0, 0, 0)


class Pic:
    def __init__(self):
        self.img = Image.new("RGBA", (N, N), BLANK)
        self.d = ImageDraw.Draw(self.img)

    # --- basic shapes (no anti-aliasing, so edges stay pixel-sharp) ---
    def poly(self, pts, c, dx=0, dy=0):
        self.d.polygon([(x + dx, y + dy) for x, y in pts], fill=C[c])

    def ell(self, box, c, dx=0, dy=0):
        x0, y0, x1, y1 = box
        self.d.ellipse((x0 + dx, y0 + dy, x1 + dx, y1 + dy), fill=C[c])

    def line(self, pts, c, w, dx=0, dy=0):
        self.d.line([(x + dx, y + dy) for x, y in pts], fill=C[c], width=w, joint="curve")

    def px(self, x, y, c):
        if 0 <= x < N and 0 <= y < N:
            self.img.putpixel((x, y), C[c])

    def clipped(self, draw_fn, clip_fn):
        """Draw markings only inside a body part (so patches never spill outside)."""
        layer = Pic()
        draw_fn(layer)
        mask = Image.new("L", (N, N), 0)
        clip_fn(ImageDraw.Draw(mask))
        alpha = ImageChops.multiply(layer.img.getchannel("A"), mask)
        layer.img.putalpha(alpha)
        self.img.alpha_composite(layer.img)

    # --- finishing: soft shading + dark outline, like hand-made sprites ---
    def finish(self):
        img = self.img
        px = img.load()
        filled = lambda x, y: 0 <= x < N and 0 <= y < N and px[x, y][3] > 0 and px[x, y] != C["Z"]
        out = img.copy()
        o = out.load()
        for y in range(N):
            for x in range(N):
                if not filled(x, y):
                    continue
                c = px[x, y]
                if c == C["W"] and not filled(x, y + 1):
                    o[x, y] = C["S"]                       # underside shadow
                if c == C["B"] and not filled(x, y - 1):
                    o[x, y] = C["H"]                       # lit top edge
        for y in range(N):
            for x in range(N):
                if px[x, y][3] == 0:
                    if any(filled(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        o[x, y] = C["O"]
        return out.resize((N * SCALE, N * SCALE), Image.NEAREST)


# ======================= SIDE VIEW (facing right) =======================
TORSO = [(10, 22), (14, 19), (22, 19), (29, 19), (33, 20), (36, 23), (37, 28), (35, 32),
         (31, 33), (26, 31), (20, 29), (15, 29), (11, 30), (9, 27)]
NECK = [(30, 22), (33, 16), (36, 13), (40, 13), (40, 18), (38, 24), (36, 28), (32, 27)]
SKULL = (32, 6, 42, 16)
MUZZLE = [(39, 9), (43, 10), (46, 12), (46, 15), (43, 17), (39, 17), (37, 14)]
EAR = [(33, 7), (36, 6), (37, 9), (36, 15), (34, 17), (32, 15), (32, 10)]
EAR_UP = [(33, 9), (36, 7), (34, 5), (30, 3), (26, 2), (25, 4), (28, 7)]   # falling: ear flapping up and back
SADDLE = [(16, 17), (32, 17), (33, 21), (30, 26), (29, 34), (22, 34), (20, 28), (16, 23)]
RUMP = [(8, 18), (14, 17), (14, 21), (12, 27), (8, 28)]

TAILS = {
    "up":   [(11, 22), (8, 19), (6, 15), (7, 11), (9, 9)],
    "high": [(11, 22), (9, 18), (9, 13), (11, 10), (13, 9)],
    "back": [(11, 22), (7, 20), (4, 17), (3, 13), (4, 10)],
    "low":  [(10, 24), (7, 25), (4, 28), (3, 32), (4, 35)],
    "stream": [(11, 22), (8, 19), (6, 16), (4, 13), (3, 10)],   # falling: blown up and back
}


def side_head(p, dx=0, dy=0, eye="open", tongue=False, ears="down"):
    p.ell(SKULL, "B", dx, dy)
    p.poly(MUZZLE, "B", dx, dy)
    # white front of the muzzle and lower jaw (cheek and eye area stay black)
    p.poly([(41, 10), (43, 10), (46, 12), (46, 15), (43, 17), (39, 17), (39, 15), (41, 14)], "W", dx, dy)
    # white blaze running over the forehead down to the muzzle
    p.poly([(37, 6), (40, 6), (43, 9), (45, 11), (43, 12), (40, 9), (38, 8)], "W", dx, dy)
    # freckles on the muzzle
    for x, y in ((42, 14), (40, 16), (44, 15), (42, 12), (43, 16), (44, 13)):
        p.px(x + dx, y + dy, "G")
    # big black nose
    for x, y in ((45, 11), (46, 11), (45, 12), (46, 12), (46, 13), (45, 13)):
        p.px(x + dx, y + dy, "N")
    p.px(45 + dx, 11 + dy, "n")
    # mouth line
    for x in (41, 42, 43):
        p.px(x + dx, 17 + dy, "G")
    # eye (amber, with a heavy lid for his droopy look)
    if eye == "open":
        p.px(38 + dx, 10 + dy, "E")
        p.px(39 + dx, 10 + dy, "E")
        p.px(39 + dx, 11 + dy, "P")
    else:
        p.px(38 + dx, 10 + dy, "G")
        p.px(39 + dx, 10 + dy, "G")
    if ears == "up":
        p.poly(EAR_UP, "B", dx, dy)
        for x, y in ((27, 3), (28, 3), (31, 4)):
            p.px(x + dx, y + dy, "H")
    else:
        # floppy ear with the tip folded forward
        p.poly(EAR, "B", dx, dy)
        p.px(36 + dx, 7 + dy, "H")
        p.px(37 + dx, 8 + dy, "H")
    if tongue:
        for x, y in ((43, 17), (44, 17), (43, 18), (44, 18), (44, 19)):
            p.px(x + dx, y + dy, "T")


def side_body(p, dx=0, dy=0, tail="up"):
    p.line(TAILS[tail], "W", 2, dx, dy)
    tx, ty = TAILS[tail][-1]
    p.px(tx + dx, ty + dy, "S")
    p.poly(TORSO, "W", dx, dy)
    p.clipped(lambda q: (q.poly(SADDLE, "B", dx, dy), q.poly(RUMP, "B", dx, dy)),
              lambda m: m.polygon([(x + dx, y + dy) for x, y in TORSO], fill=255))
    p.poly(NECK, "W", dx, dy)


def side_leg(p, pts, far, speck_pts=()):
    c = "F" if far else "W"
    p.line(pts, c, 3)
    fx, fy = pts[-1]
    p.d.rectangle((fx - 1, fy, fx + 2, fy + 1), fill=C[c])   # paw
    if not far:
        for x, y in speck_pts:
            p.px(x, y, "G")


def front_leg_pts(sx, foot_dx, lift):
    """Shoulder at (sx, 30); paw on the ground at y=45 (or raised when lifted)."""
    fy = 45 - lift
    return [(sx, 29), (sx + foot_dx // 2, 37 - lift // 2), (sx + foot_dx, fy)]


def back_leg_pts(hx, foot_dx, lift):
    """Hip high in the thigh, knee forward, hock back — the dog-leg shape."""
    fy = 45 - lift
    return [(hx, 26), (hx + 3 + foot_dx // 2, 33), (hx - 1 + foot_dx, 39 - lift // 2), (hx + foot_dx, fy)]


def standing(legs, tail="up", bob=0, tongue=False, ears="down", tilt=0):
    """legs = (back_far, back_near, front_far, front_near) as (foot_dx, lift)."""
    p = Pic()
    (bfx, bfl), (bnx, bnl), (ffx, ffl), (fnx, fnl) = legs
    side_leg(p, [(x, y + bob) for x, y in back_leg_pts(14, bfx, bfl)], far=True)
    side_leg(p, [(x, y + bob) for x, y in front_leg_pts(30, ffx, ffl)], far=True)
    side_body(p, dy=bob, tail=tail)
    side_head(p, dy=bob, tongue=tongue, ears=ears)
    # near hind leg: thick thigh, then thin lower leg
    bp = [(x, y + bob) for x, y in back_leg_pts(12, bnx, bnl)]
    p.line(bp[:2], "W", 5)
    side_leg(p, bp, far=False, speck_pts=[(bp[2][0], bp[2][1] + 2), (bp[3][0] + 1, bp[3][1] - 2)])
    fp = [(x, y + bob) for x, y in front_leg_pts(33, fnx, fnl)]
    side_leg(p, fp, far=False, speck_pts=[(fp[1][0] + 1, fp[1][1]), (fp[2][0], fp[2][1] - 3),
                                          (fp[1][0], fp[1][1] + 3)])
    if tilt:
        # nose-up tilt in degrees; done before finish() so the outline traces the tilted shape
        p.img = p.img.rotate(tilt, resample=Image.NEAREST, center=(N / 2, 20))
        p.d = ImageDraw.Draw(p.img)
    return p


def lying(eye="open", head_drop=0, zs=()):
    """The pose from the sunny photo: belly down, front legs stretched forward."""
    p = Pic()
    dy = 11
    p.line([(36, 44), (45, 44)], "F", 2)          # far front leg
    p.d.rectangle((44, 43, 46, 45), fill=C["F"])
    p.line([(10, 36), (6, 38), (4, 41), (6, 44), (10, 45)], "W", 2)   # tail curled on the floor
    p.poly(TORSO, "W", 0, dy)
    p.clipped(lambda q: (q.poly(SADDLE, "B", 0, dy), q.poly(RUMP, "B", 0, dy)),
              lambda m: m.polygon([(x, y + dy) for x, y in TORSO], fill=255))
    p.poly(NECK, "W", 0, dy)
    # flat belly on the floor
    p.d.rectangle((12, 40, 37, 45), fill=C["W"])
    p.clipped(lambda q: q.poly(SADDLE, "B", 0, dy),
              lambda m: m.rectangle((12, 40, 36, 45), fill=255))
    side_head(p, dx=head_drop // 2, dy=dy + head_drop, eye=eye)
    # folded hind leg: round thigh with the rump patch, paw tucked forward
    p.ell((7, 33, 20, 45), "W")
    p.clipped(lambda q: q.poly([(6, 30), (14, 30), (12, 38), (6, 38)], "B"),
              lambda m: m.ellipse((7, 33, 20, 45), fill=255))
    p.d.rectangle((18, 44, 23, 45), fill=C["W"])
    p.px(20, 44, "G")
    # near front leg stretched out along the floor
    p.line([(33, 44), (44, 44)], "W", 3)
    p.d.rectangle((44, 43, 47, 45), fill=C["W"])
    for x in (37, 40, 42):
        p.px(x, 44, "G")
    for zx, zy in zs:
        p.d.line([(zx, zy), (zx + 2, zy)], fill=C["Z"])
        p.px(zx + 1, zy + 1, "Z")
        p.d.line([(zx, zy + 2), (zx + 2, zy + 2)], fill=C["Z"])
    return p


# ======================= FRONT VIEW (sitting, looking at you) =======================
def front(tilt=0, tongue=False, blink=False):
    p = Pic()
    m = lambda pts: [(48 - x, y) for x, y in pts]   # mirror left<->right
    # haunches, chest, legs
    for box in ((9, 34, 21, 46), (27, 34, 39, 46)):
        p.ell(box, "W")
    p.clipped(lambda q: (q.d.rectangle((8, 33, 13, 38), fill=C["B"]),
                         q.d.rectangle((35, 33, 40, 38), fill=C["B"])),
              lambda k: (k.ellipse((9, 34, 21, 46), fill=255), k.ellipse((27, 34, 39, 46), fill=255)))
    p.ell((13, 21, 35, 44), "W")
    p.clipped(lambda q: (q.poly([(14, 24), (19, 24), (17, 31), (14, 31)], "B"),
                         q.poly(m([(14, 24), (19, 24), (17, 31), (14, 31)]), "B")),
              lambda k: k.ellipse((13, 21, 35, 44), fill=255))
    for lx in (19, 26):
        p.d.rectangle((lx, 32, lx + 3, 44), fill=C["W"])
        p.d.rectangle((lx - 1, 44, lx + 4, 46), fill=C["W"])
        for sx, sy in ((lx + 1, 35), (lx + 2, 38), (lx, 41)):
            p.px(sx, sy, "G")
    for x in (19, 21, 27, 29):
        p.px(x, 46, "S")
    p.d.rectangle((18, 15, 30, 24), fill=C["W"])          # neck

    dx = tilt
    lt, rt = (1, -1) if tilt < 0 else (-1, 1) if tilt > 0 else (0, 0)
    ear = [(17, 4), (14, 5), (12, 9), (12, 16 + lt), (14, 17 + lt), (16, 11)]
    p.poly(ear, "B", dx)
    p.poly([(48 - x, y + (rt - lt if i in (3, 4) else 0)) for i, (x, y) in enumerate(ear)], "B", dx)
    p.px(13 + dx, 8, "H"); p.px(35 + dx, 8, "H")
    # head: black, white blaze widening into a white freckled muzzle
    p.ell((15, 2, 33, 21), "B", dx)
    p.poly([(23, 2), (25, 2), (26, 8), (28, 13), (20, 13), (22, 8)], "W", dx)
    p.ell((19, 12, 29, 27), "W", dx)
    for x, y in ((20, 16), (21, 19), (20, 21), (28, 16), (27, 19), (28, 21), (23, 10), (25, 14),
                 (22, 25), (26, 25), (24, 6)):
        p.px(x + dx, y, "G")
    # big black nose
    p.ell((20, 17, 28, 22), "N", dx)
    p.px(22 + dx, 18, "n"); p.px(23 + dx, 18, "n")
    p.px(22 + dx, 21, "P"); p.px(26 + dx, 21, "P")
    p.d.line([(23 + dx, 24), (25 + dx, 24)], fill=C["G"])
    if tongue:
        p.d.rectangle((23 + dx, 24, 25 + dx, 26), fill=C["T"])
        p.px(24 + dx, 25, "G")
    # droopy amber eyes in the black patches
    for ex in (18, 28):
        if blink:
            p.d.line([(ex + dx, 10), (ex + 1 + dx, 10)], fill=C["G"])
        else:
            p.d.rectangle((ex + dx, 9, ex + 1 + dx, 10), fill=C["E"])
            p.px(ex + (1 if ex < 24 else 0) + dx, 10, "P")
    return p


def make_frames():
    walk = [
        standing([(3, 0), (-3, 0), (-3, 0), (3, 0)], "up", 0),
        standing([(0, 0), (0, 3), (0, 3), (0, 0)], "high", -1),
        standing([(-3, 0), (3, 0), (3, 0), (-3, 0)], "up", 0),
        standing([(0, 3), (0, 0), (0, 0), (0, 3)], "back", -1),
    ]
    idle = [lying(head_drop=2), lying(head_drop=2), lying(eye="closed", head_drop=2), lying(head_drop=2)]
    sleep = [lying("closed", 5, [(40, 16)]), lying("closed", 5, [(41, 12)]),
             lying("closed", 5, [(42, 8), (39, 16)]), lying("closed", 5, [(40, 12)])]
    happy = [front(0, tongue=True), front(-1, tongue=True),
             front(0, tongue=True, blink=True), front(1, tongue=True)]
    # Jumping onto / falling off windows. Same standing body, only the pose changes.
    # (foot_dx, lift): lift raises a paw; with bob=+3 a lift of 3 keeps paws on the ground = bent legs.
    jump = [
        standing([(-2, 6), (-2, 6), (2, 6), (2, 6)], "back", 6),      # 0: crouch, ready to spring
        standing([(-8, 3), (-7, 1), (7, 9), (8, 8)], "back", -3, tilt=5),   # 1: stretched out in the air, nose up
    ]
    # Falling: front legs reach forward and down for the landing, back legs angle backward.
    fall = [standing([(-6, 1), (-5, 0), (5, 0), (6, 1)], "stream", -1, ears="up")]
    return {"walk": walk, "idle": idle, "sleep": sleep, "happy": happy, "jump": jump, "fall": fall}


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "Resources", "frames")
    os.makedirs(out, exist_ok=True)
    images = {k: [p.finish() for p in v] for k, v in make_frames().items()}
    for name, imgs in images.items():
        for i, img in enumerate(imgs):
            img.save(os.path.join(out, f"{name}_{i}.png"))

    cell = N * SCALE
    rows = [images["walk"], images["idle"], images["sleep"], images["happy"],
            images["jump"] + images["fall"]]
    sheet = Image.new("RGBA", (cell * 4, cell * len(rows)), (236, 228, 214, 255))
    for r, row in enumerate(rows):
        for c, img in enumerate(row):
            sheet.alpha_composite(img, (c * cell, r * cell))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(
        os.path.join(here, "preview_sheet.png"))

    seq = images["walk"] * 3 + images["happy"] * 2 + images["idle"] + images["sleep"] * 2
    gif = []
    for img in seq:
        bg = Image.new("RGBA", img.size, (236, 228, 214, 255))
        bg.alpha_composite(img)
        gif.append(bg.convert("RGB").resize((img.width * 3, img.height * 3), Image.NEAREST))
    gif[0].save(os.path.join(here, "preview.gif"), save_all=True, append_images=gif[1:],
                duration=160, loop=0)
    print("done:", {k: len(v) for k, v in images.items()})


if __name__ == "__main__":
    main()
