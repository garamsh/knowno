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


def scrawl(s: Sheet, x: float, y: float, title: str, lines: list[str], size: int = 44) -> None:
    """A pen note whose [title] is clear and whose [lines] are written too fast to read."""
    s.text(x, y, title, size + 8, PEN, BLUE)
    top = int(y + size + 14)
    for i, text in enumerate(lines):
        s.text(x, top + i * size, text, size, PEN, BLUE)
    font = ImageFont.truetype(str(generate.FONTS / PEN), size)
    right = int(x + max(font.getlength(text) for text in lines)) + 12
    box = (int(x) - 4, top - 4, right, top + len(lines) * size + 8)
    patch = np.asarray(s.image.crop(box))
    # Each row and column is shifted on its own, as strokes run together in a hurried hand.
    rows, columns = np.mgrid[0 : patch.shape[0], 0 : patch.shape[1]]
    across = columns + 9 * np.sin(rows / 4.1) + 7 * np.sin(columns / 6.3 + rows / 9)
    down = rows + 8 * np.sin(columns / 5.2) + 4 * np.sin(columns / 2.7)
    moved = patch[
        np.clip(down, 0, patch.shape[0] - 1).astype(int),
        np.clip(across, 0, patch.shape[1] - 1).astype(int),
    ]
    s.image.paste(Image.fromarray(moved).filter(ImageFilter.GaussianBlur(2.2)), box[:2])


def joseon() -> Image.Image:
    s = Sheet()
    s.draw.rectangle((0, 0, 1240, 100), fill=(190, 215, 235))
    s.text(50, 26, "12  조선의 건국과 통치 체제", 44)
    s.text(50, 130, "1) 나라의 기틀을 다진 왕들", 34)
    for i, (text, mark) in enumerate([
        ("태조 : 1392년 조선을 세우고 한양으로 도읍을 옮겼다", "한양"),
        ("태종 : 6조 직계제를 실시하고 호패법을 시행했다", "6조 직계제"),
        ("세조 : 직전법을 실시하고 집현전을 없앴다", "직전법"),
        ("성종 : 경국대전을 완성하고 홍문관을 두었다", "경국대전"),
    ]):
        s.line(70, 185 + i * 48, text, 27, circle=mark)
    scrawl(s, 830, 125, "훈구 vs 사림", ["훈구: 세조 때 공신, 큰 땅", "사림: 길재의 제자들, 3사", "네 번의 사화로 다툼"])
    s.text(50, 400, "2) 세종의 업적", 34)
    s.star(35, 420, 18)
    for i, (text, mark) in enumerate([
        ("집현전을 두어 학문을 연구하게 했다", "집현전"),
        ("훈민정음을 만들어 1446년에 반포했다", "훈민정음"),
        ("의정부 서사제를 실시해 재상의 권한을 넓혔다", "의정부 서사제"),
        ("최윤덕과 김종서를 보내 4군 6진을 개척했다", "4군 6진"),
        ("이종무를 보내 쓰시마섬을 정벌했다", ""),
        ("공법을 실시해 토지의 질과 풍흉에 따라 세금을 거뒀다", "공법"),
        ("우리 땅에 맞는 농사법을 모아 농사직설을 펴냈다", "농사직설"),
    ]):
        s.line(70, 455 + i * 48, text, 27, under=mark)
    s.text(50, 815, "3) 중앙의 관청", 34)
    top, rows = 870, [
        ("관청", "하는 일"),
        ("의정부", "재상들이 모여 나라의 큰일을 의논한다"),
        ("6조", "정책을 나누어 맡아 집행한다"),
        ("승정원", "왕의 명령을 전하는 비서 기관이다"),
        ("의금부", "왕의 명을 받아 큰 죄인을 다스린다"),
        ("사헌부", "관리의 잘못을 살핀다"),
        ("사간원", "왕에게 옳은 말을 올린다"),
        ("홍문관", "왕의 물음에 답하고 책을 관리한다"),
    ]
    for r, row in enumerate(rows):
        y = top + r * 46
        s.draw.rectangle((60, y, 900, y + 46), outline=(100, 100, 100), width=2)
        for x, cell in zip((80, 250), row):
            s.text(x, y + 9, cell, 26)
    s.draw.line((230, top, 230, top + len(rows) * 46), fill=(100, 100, 100), width=2)
    s.text(920, 1080, "3사 = 사헌부", 46, PEN, BLUE)
    s.text(920, 1125, "사간원 홍문관", 46, PEN, BLUE)
    s.text(50, 1280, "4) 지방과 교육", 34)
    for i, text in enumerate([
        "전국을 8도로 나누고 관찰사를 보냈다",
        "모든 군현에 수령을 보내고, 향리는 수령을 도왔다",
        "유향소는 수령을 돕고 향리의 잘못을 살폈다",
        "성균관은 최고 교육 기관, 향교는 지방의 교육 기관이다",
        "과거는 문과, 무과, 잡과로 나뉘었다",
    ]):
        s.line(70, 1335 + i * 48, text, 27)
    s.draw.rectangle((50, 1600, 1190, 1720), outline=(120, 150, 190), width=3)
    s.text(75, 1615, "확인  01 세조는 집현전을 두었다. ( O / X )", 27)
    s.text(75, 1662, "      02 승정원은 왕의 비서 기관이다. ( O / X )", 27)
    return s.image


def market() -> Image.Image:
    s = Sheet()
    s.text(50, 50, "II-2  시장 가격은 어떻게 정해질까", 44)
    s.text(50, 140, "가. 수요와 공급", 34)
    for i, text in enumerate([
        "수요는 어떤 상품을 사려는 욕구이고, 수요량은 그 가격에서 사려는 양이다.",
        "가격이 오르면 수요량이 줄어드는 것을 수요 법칙이라고 한다.",
        "공급은 어떤 상품을 팔려는 욕구이고, 공급량은 그 가격에서 팔려는 양이다.",
        "가격이 오르면 공급량이 늘어나는 것을 공급 법칙이라고 한다.",
        "수요량과 공급량이 같아지는 가격을 균형 가격이라고 한다.",
        "가격이 균형보다 높으면 초과 공급이 생겨 가격이 내려간다.",
        "가격이 균형보다 낮으면 초과 수요가 생겨 가격이 올라간다.",
    ]):
        s.line(60, 200 + i * 50, text, 27)
    s.text(50, 590, "나. 수요를 바꾸는 것", 34)
    for i, text in enumerate([
        "소득이 늘면 대부분의 상품은 수요가 늘어난다.",
        "대체재는 서로 바꾸어 쓸 수 있는 상품이다. 돼지고기와 닭고기가 그렇다.",
        "대체재의 가격이 오르면 이 상품의 수요는 늘어난다.",
        "보완재는 함께 쓸 때 더 만족스러운 상품이다. 자동차와 휘발유가 그렇다.",
        "보완재의 가격이 오르면 이 상품의 수요는 줄어든다.",
        "앞으로 가격이 오를 것으로 보이면 지금의 수요가 늘어난다.",
    ]):
        s.line(60, 650 + i * 50, text, 27)
    s.text(50, 990, "다. 공급을 바꾸는 것", 34)
    for i, text in enumerate([
        "원자재 값이나 임금이 오르면 공급이 줄어든다.",
        "생산 기술이 발전하면 공급이 늘어난다.",
        "공급자의 수가 늘어나면 공급이 늘어난다.",
    ]):
        s.line(60, 1050 + i * 50, text, 27)
    s.text(50, 1240, "라. 시장 가격이 하는 일", 34)
    for i, text in enumerate([
        "가격은 생산자와 소비자에게 신호등 역할을 한다.",
        "애덤 스미스는 가격의 이런 기능을 보이지 않는 손이라고 불렀다.",
    ]):
        s.line(60, 1300 + i * 50, text, 27)
    scrawl(s, 70, 1440, "탄력성 정리", ["필수품은 1보다 작아 비탄력적", "사치품은 1보다 커서 탄력적", "대체재가 많을수록 커진다"], 48)
    return s.image


def arrow(s: Sheet, start: tuple, bend: tuple, end: tuple) -> None:
    """An arrow drawn from [start] over [bend] to [end]."""
    points = [
        tuple((1 - t) ** 2 * a + 2 * (1 - t) * t * b + t**2 * c for a, b, c in zip(start, bend, end))
        for t in np.linspace(0, 1, 40)
    ]
    s.draw.line(points, fill=(60, 90, 150), width=5)
    angle = np.arctan2(end[1] - points[-4][1], end[0] - points[-4][0])
    s.draw.polygon(
        [end] + [(end[0] - 26 * np.cos(angle + d), end[1] - 26 * np.sin(angle + d)) for d in (0.45, -0.45)],
        fill=(60, 90, 150),
    )


def crossing() -> Image.Image:
    """A page whose map alone tells from where each thing went: the labels name no country."""
    s = Sheet()
    s.draw.rectangle((0, 0, 1240, 100), fill=(205, 225, 200))
    s.text(50, 26, "09  삼국과 가야의 문화가 바다를 건너다", 44)
    s.text(50, 135, "1) 고분에 남은 문화", 34)
    for i, (text, mark) in enumerate([
        ("고구려 : 굴식 돌방무덤에 벽화를 그렸다", "굴식 돌방무덤"),
        ("백제 : 무령왕릉은 벽돌무덤이며 중국 남조의 영향을 받았다", "벽돌무덤"),
        ("신라 : 돌무지덧널무덤에서 금관이 나왔다", "돌무지덧널무덤"),
        ("가야 : 철을 덩이쇠로 만들어 화폐처럼 썼다", "덩이쇠"),
    ]):
        s.line(70, 195 + i * 56, text, 30, circle=mark)
    s.text(50, 450, "2) 바다를 건너간 문화", 34)
    s.draw.rectangle((60, 510, 1180, 1500), outline=(110, 110, 110), width=3)
    s.draw.line(
        [(330, 560), (300, 680), (360, 800), (300, 930), (330, 1080), (420, 1190), (560, 1200), (640, 1110), (650, 960), (600, 800), (640, 660), (720, 560)],
        fill=(120, 120, 120), width=4,
    )
    s.draw.line([(900, 1450), (850, 1330), (930, 1240), (1080, 1200), (1170, 1120)], fill=(120, 120, 120), width=4)
    places = {"고": (450, 660), "백": (390, 960), "신": (580, 960), "가": (500, 1110), "왜": (1010, 1350)}
    for start, bend, tip in (
        ("고", (1130, 640), (1030, 1305)),
        ("신", (800, 960), (985, 1310)),
        ("가", (720, 1200), (965, 1340)),
        ("백", (420, 1420), (965, 1365)),
    ):
        arrow(s, places[start], bend, tip)
    for name, (x, y) in places.items():
        s.draw.ellipse((x - 36, y - 36, x + 36, y + 36), fill=(250, 235, 190), outline=(90, 90, 90), width=3)
        s.text(x - 18, y - 21, name, 36)
    for x, y, title, more in (
        (790, 570, "담징", "7C 종이와 먹의 제조법"),
        (670, 850, "배를 만드는 기술", "저수지를 쌓는 기술"),
        (670, 1075, "토기", "스에키에 영향"),
        (430, 1385, "왕인", "4C 천자문과 논어"),
    ):
        s.text(x, y, title, 30)
        s.text(x, y + 40, more, 25)
    s.text(430, 1520, "삼국과 가야 문화의 전파", 26)
    s.draw.rectangle((50, 1600, 1190, 1700), outline=(130, 170, 120), width=3)
    s.text(75, 1630, "확인  01 무령왕릉은 돌무지덧널무덤이다. ( O / X )", 27)
    return s.image


PAGES = {
    "blood": (blood, 90),
    "rocks": (rocks, 0),
    "redox": (redox, 0),
    "joseon": (joseon, 0),
    "market": (market, 0),
    "crossing": (crossing, 0),
}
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
