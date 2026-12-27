# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==12.3.0", "numpy==2.5.3", "fonttools==4.66.1"]
# ///
"""Writes the assistant eval's marked-up study pages into tools/eval/assistant/pages/.

Regenerate from the repository root with:

    uv run --script tools/eval/assistant/pages.py

Each page is made up for the eval: a print page a learner circled, underlined, starred and wrote
beside, or a handwritten one with a smudge. It is photographed as the photo eval's pages are, by
tools/eval/generate.py's `photograph`, from a fixed seed. What each page teaches is in cases.json.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent))
import generate  # noqa: E402

PRINT = "NanumGothic-Regular.ttf"
PEN = "NanumPenScript-Regular.ttf"
RED = (200, 40, 50)
BLUE = (40, 60, 150)
BLACK = (25, 25, 25)


class Sheet:
    def __init__(self) -> None:
        self.image = Image.new("RGB", (1240, 1754), (250, 248, 240))
        self.draw = ImageDraw.Draw(self.image)

    def text(self, x: float, y: float, text: str, size: int, face: str = PRINT, ink=BLACK) -> tuple:
        font = ImageFont.truetype(str(generate.FONTS / face), size)
        self.draw.text((x, y), text, font=font, fill=ink)
        return self.draw.textbbox((x, y), text, font=font)

    def line(self, x: float, y: float, text: str, size: int = 32, circle: str = "", under: str = "") -> None:
        """A printed line, with [circle] circled and [under] underlined in red pen."""
        self.text(x, y, text, size)
        font = ImageFont.truetype(str(generate.FONTS / PRINT), size)
        for part, kind in ((circle, "circle"), (under, "under")):
            if not part:
                continue
            left = x + font.getlength(text[: text.index(part)])
            right = left + font.getlength(part)
            if kind == "circle":
                self.draw.ellipse((left - 12, y - 10, right + 12, y + size + 14), outline=RED, width=4)
            else:
                points = [(px, y + size + 8 + 3 * np.sin(px / 9)) for px in np.arange(left, right, 4)]
                self.draw.line(points, fill=RED, width=4)

    def star(self, x: float, y: float, r: float = 20) -> None:
        points = [
            (x + (r if i % 2 == 0 else r * 0.42) * np.sin(i * np.pi / 5),
             y - (r if i % 2 == 0 else r * 0.42) * np.cos(i * np.pi / 5))
            for i in range(10)
        ]
        self.draw.polygon(points, fill=RED)


def blood() -> Image.Image:
    s = Sheet()
    s.draw.rectangle((0, 0, 1240, 110), fill=(238, 190, 110))
    s.text(60, 30, "3단원  혈액과 순환", 48)
    s.text(60, 150, "1) 혈액의 구성", 38)
    s.line(90, 220, "적혈구 : 헤모글로빈으로 산소를 운반한다", circle="헤모글로빈")
    s.line(90, 285, "백혈구 : 식균 작용으로 몸을 지킨다", circle="식균 작용")
    s.line(90, 350, "혈소판 : 출혈이 나면 혈액을 응고시킨다", circle="응고")
    s.line(90, 415, "혈장 : 영양소와 노폐물을 나른다")
    s.text(60, 510, "2) 심장의 구조", 38)
    s.star(70, 600)
    s.line(100, 580, "좌심실 : 온몸으로 혈액을 내보낸다. 벽이 가장 두껍다", under="벽이 가장 두껍다")
    s.line(100, 645, "우심실 : 폐로 혈액을 내보낸다")
    s.line(100, 710, "좌심방 : 폐에서 온 혈액을 받는다")
    s.line(100, 775, "우심방 : 온몸을 돈 혈액을 받는다")
    s.star(70, 860)
    s.line(100, 840, "판막 : 혈액이 거꾸로 흐르는 것을 막는다", under="거꾸로 흐르는 것을 막는다")
    s.text(60, 935, "3) 혈관", 38)
    s.line(100, 1005, "동맥 : 심장에서 나가는 혈액이 흐르고 벽이 두껍다")
    s.line(100, 1070, "정맥 : 심장으로 들어오는 혈액이 흐르고 판막이 있다")
    s.line(100, 1135, "모세혈관 : 벽이 한 겹이라 물질 교환이 일어난다")
    # The heart's plan beside the text.
    s.draw.rectangle((900, 180, 1180, 460), outline=(120, 120, 120), width=3)
    s.draw.line((1040, 180, 1040, 460), fill=(120, 120, 120), width=3)
    s.draw.line((900, 320, 1180, 320), fill=(120, 120, 120), width=3)
    for x, y, name in ((915, 230, "우심방"), (1060, 230, "좌심방"), (915, 370, "우심실"), (1060, 370, "좌심실")):
        s.text(x, y, name, 32)
    s.text(945, 470, "심장의 단면", 26)
    # Pen notes in the margin.
    s.text(640, 1215, "체순환 vs 폐순환", 58, PEN, BLUE)
    s.text(560, 1285, "체: 좌심실 > 온몸 > 우심방", 52, PEN, BLUE)
    s.text(560, 1345, "폐: 우심실 > 폐 > 좌심방", 52, PEN, BLUE)
    s.text(60, 1225, "동맥혈 = 산소 많음", 52, PEN, BLUE)
    s.draw.rectangle((50, 1430, 1190, 1700), outline=(210, 130, 130), width=3)
    s.text(80, 1450, "OX로 확인하기", 34, ink=(170, 60, 60))
    s.text(80, 1510, "01 적혈구는 식균 작용을 한다.  ( O / X )", 30)
    s.text(80, 1565, "02 우심실은 온몸으로 혈액을 내보낸다.  ( O / X )", 30)
    s.text(80, 1620, "03 정맥에는 판막이 있다.  ( O / X )", 30)
    return s.image


def rocks() -> Image.Image:
    s = Sheet()
    s.text(60, 50, "II. 지각의 물질   암석과 광물", 46)
    s.text(60, 150, "1. 암석의 분류", 38)
    top, rows = 215, [
        ("구분", "만들어지는 과정", "예"),
        ("화성암", "마그마가 식어서 굳는다", "현무암, 화강암"),
        ("퇴적암", "퇴적물이 다져지고 굳는다", "사암, 석회암"),
        ("변성암", "열과 압력을 받아 변한다", "대리암, 편마암"),
    ]
    for r, row in enumerate(rows):
        y = top + r * 75
        s.draw.rectangle((60, y, 1180, y + 75), outline=(90, 90, 90), width=2)
        for x, cell in zip((80, 330, 830), row):
            s.text(x, y + 20, cell, 32)
    for x in (310, 810):
        s.draw.line((x, top, x, top + 300), fill=(90, 90, 90), width=2)
    s.star(35, 190, 24)
    s.text(780, 135, "여기 시험!! 꼭 외우기", 60, PEN, RED)
    s.text(60, 580, "2. 화성암의 구분", 38)
    s.line(90, 650, "화산암 : 지표에서 빨리 식어 결정이 작다")
    s.line(90, 715, "심성암 : 땅속에서 천천히 식어 결정이 크다")
    s.text(60, 820, "3. 광물의 성질", 38)
    s.line(90, 890, "굳기 : 서로 긁어 보아 비교한다")
    s.line(90, 955, "조흔색 : 조흔판에 긁었을 때 나타나는 가루의 색")
    s.line(90, 1020, "자철석 : 자석에 붙는다")
    s.line(90, 1085, "방해석 : 염산과 반응해 기포가 생긴다")
    s.draw.line((60, 860, 1150, 1140), fill=BLUE, width=5)
    s.draw.line((1150, 860, 60, 1140), fill=BLUE, width=5)
    s.text(720, 805, "시험 범위 아님", 58, PEN, BLUE)
    s.text(60, 1220, "준비물: 색연필, 루페 (목요일까지)", 54, PEN, BLUE)
    s.text(60, 1300, "모둠 발표 순서 2조 > 4조 > 1조", 54, PEN, BLUE)
    return s.image


def redox() -> Image.Image:
    s = Sheet()
    for y in range(190, 1700, 88):
        s.draw.line((40, y, 1200, y), fill=(200, 212, 225), width=2)
    s.text(60, 70, "화학 필기  - 산화와 환원", 84, PEN, BLUE)
    lines = [
        "산화 : 전자를 잃는다 / 산소를 얻는다",
        "환원 : 전자를 얻는다 / 산소를 잃는다",
        "산화제 : 남을 산화시키고 자신은 환원됨",
        "산화와 환원은 항상 동시에 일어난다",
        "실험에서 쓴 지시약 : ",
        "중화 반응 : 산 + 염기 > 물 + 염",
    ]
    for i, text in enumerate(lines):
        s.text(70, 215 + i * 176, text, 74, PEN, BLUE)
    # A smudge over the one word nothing else on the page tells.
    s.text(600, 215 + 4 * 176, "페놀프탈레인", 74, PEN, BLUE)
    box = (580, 905, 1010, 1030)
    patch = s.image.crop(box).filter(ImageFilter.GaussianBlur(26))
    s.image.paste(patch, box[:2])
    s.draw.ellipse((620, 930, 960, 1005), fill=(150, 158, 190))
    s.image.paste(s.image.crop(box).filter(ImageFilter.GaussianBlur(14)), box[:2])
    return s.image


PAGES = {"blood": (blood, 90), "rocks": (rocks, 0), "redox": (redox, 0)}
LIGHT = generate.Distortion(perspective=0.02, rotation=3, shadow=0.7, blur=0.8, noise=5, quality=80)


def main() -> None:
    for index, (name, (draw, turn)) in enumerate(PAGES.items()):
        rng = np.random.default_rng([generate.SEED, 1000 + index])
        photo = generate.photograph(draw(), rng, LIGHT)
        if turn:
            photo = photo.rotate(-turn, expand=True)
        photo.save(HERE / "pages" / f"{name}.jpg", quality=LIGHT.quality)


if __name__ == "__main__":
    main()
