// Written by tools/brand/generate.mjs from tools/brand/home-scene/; run make
// brand after changing it.
// dart format off
part of 'home_scene.dart';

/// Where the sky's foot is on the 400-wide frame the scene is drawn on.
const _foot = 413.0;

/// The colours of the scene, light and dark.
enum _Ink {
  far(Color(0xFF3052D7), Color(0xFF1F3782)),
  mid(Color(0xFF4164DE), Color(0xFF264191)),
  midLine(Color(0xFF3051CC), Color(0xFF1C3278)),
  near(Color(0xFF5B7AE6), Color(0xFF3452A4)),
  cloud(Color(0xFF6F8CF0), Color(0xFF3A56A8)),
  cloudLine(Color(0xFF5170DF), Color(0xFF2B4490)),
  leaf(Color(0xFF3F9A6B), Color(0xFF3B8A63)),
  leafLine(Color(0xFF2F7D55), Color(0xFF2C6C4D)),
  gold(Color(0xFFF2B84B), Color(0xFFD9A443)),
  goldLine(Color(0xFFD4962B), Color(0xFFB4832E)),
  trunk(Color(0xFFA8673A), Color(0xFF8C5A38));

  const _Ink(this.light, this.dark);

  final Color light;
  final Color dark;
}

/// The scene's parts, back to front, each its box and, for one that moves, the
/// point it stands on, on the frame.
enum ScenePart {
  cloud1(Rect.fromLTRB(-26.9, 94, 64.2, 137.2), Offset(20, 116)),
  cloud2(Rect.fromLTRB(298.1, 146.8, 355.8, 174), Offset(328, 160)),
  cloud3(Rect.fromLTRB(22, 210.5, 90.8, 243.1), Offset(54, 227)),
  far1(Rect.fromLTRB(32.5, 330, 191.5, 430)),
  far2(Rect.fromLTRB(205.9, 322, 386.1, 432)),
  mid(Rect.fromLTRB(262, 300, 474, 430)),
  near(Rect.fromLTRB(-78.7, 326, 122.7, 436)),
  tree1(Rect.fromLTRB(44.7, 355.7, 84.2, 402.6), Offset(64, 398)),
  tree2(Rect.fromLTRB(0, 350, 53.3, 413.2), Offset(26, 407)),
  tree3(Rect.fromLTRB(310.3, 362.8, 340.4, 398.5), Offset(325, 395)),
  tree4(Rect.fromLTRB(344.8, 350.8, 396.4, 412), Offset(370, 406));

  const ScenePart(this.box, [this.pivot]);

  final Rect box;
  final Offset? pivot;
}

/// The shapes of [part], back to front on the frame, built at each call.
List<_Shape> _shapesOf(ScenePart part) => switch (part) {
  ScenePart.cloud1 => [
    _Shape(Path()..moveTo(-19.1, 128.3)..cubicTo(-26.9, 120.5, -19.1, 107.8, -5.4, 106.8)..cubicTo(2.5, 105.8, 8.3, 107.8, 12.3, 104.8)..cubicTo(19.1, 95, 40.7, 94, 51.5, 106.8)..cubicTo(56.4, 112.7, 62.2, 116.6, 63.2, 123.4)..cubicTo(64.2, 132.3, 54.4, 134.2, 42.6, 134.2)..cubicTo(21.1, 136.2, -10.3, 137.2, -19.1, 128.3)..close(), _Ink.cloud),
    _Shape(Path()..moveTo(12.3, 105.8)..cubicTo(18.1, 108.7, 22.1, 113.6, 23, 119.5), _Ink.cloudLine, width: 3.5),
  ],
  ScenePart.cloud2 => [
    _Shape(Path()..moveTo(303.1, 168.5)..cubicTo(298.1, 163.5, 303.1, 155.4, 311.8, 154.8)..cubicTo(316.7, 154.2, 320.5, 155.4, 322.9, 153.6)..cubicTo(327.3, 147.4, 340.9, 146.8, 347.7, 154.8)..cubicTo(350.8, 158.5, 354.6, 161, 355.2, 165.4)..cubicTo(355.8, 170.9, 349.6, 172.2, 342.2, 172.2)..cubicTo(328.5, 173.4, 308.7, 174, 303.1, 168.5)..close(), _Ink.cloud),
    _Shape(Path()..moveTo(322.9, 154.2)..cubicTo(326.7, 156.1, 329.1, 159.2, 329.8, 162.9), _Ink.cloudLine, width: 2.7),
  ],
  ScenePart.cloud3 => [
    _Shape(Path()..moveTo(84.9, 236.4)..cubicTo(90.8, 230.5, 84.9, 220.9, 74.5, 220.1)..cubicTo(68.6, 219.4, 64.2, 220.9, 61.2, 218.7)..cubicTo(56, 211.3, 39.8, 210.5, 31.6, 220.1)..cubicTo(27.9, 224.6, 23.5, 227.5, 22.7, 232.7)..cubicTo(22, 239.4, 29.4, 240.9, 38.3, 240.9)..cubicTo(54.6, 242.3, 78.2, 243.1, 84.9, 236.4)..close(), _Ink.cloud),
    _Shape(Path()..moveTo(61.2, 219.4)..cubicTo(56.8, 221.6, 53.8, 225.3, 53.1, 229.8), _Ink.cloudLine, width: 3),
  ],
  ScenePart.far1 => [
    _Shape(Path()..moveTo(109, 330)..cubicTo(131.5, 330, 145, 340, 154, 360)..cubicTo(161.5, 380, 187, 392, 191.5, 430)..lineTo(32.5, 430)..cubicTo(37, 394, 58, 380, 67, 359)..cubicTo(76, 340, 89.5, 330, 109, 330)..close(), _Ink.far),
  ],
  ScenePart.far2 => [
    _Shape(Path()..moveTo(292.6, 322)..cubicTo(318.1, 322, 333.4, 333, 343.6, 355)..cubicTo(352.1, 377, 381, 390.2, 386.1, 432)..lineTo(205.9, 432)..cubicTo(211, 392.4, 234.8, 377, 245, 353.9)..cubicTo(255.2, 333, 270.5, 322, 292.6, 322)..close(), _Ink.far),
  ],
  ScenePart.mid => [
    _Shape(Path()..moveTo(364, 300)..cubicTo(394, 300, 412, 313, 424, 339)..cubicTo(434, 365, 468, 380.6, 474, 430)..lineTo(262, 430)..cubicTo(268, 383.2, 296, 365, 308, 337.7)..cubicTo(320, 313, 338, 300, 364, 300)..close(), _Ink.mid),
    _Shape(Path()..moveTo(352, 324)..cubicTo(348, 333, 343, 340, 336, 345), _Ink.midLine, width: 5),
  ],
  ScenePart.near => [
    _Shape(Path()..moveTo(18.2, 326)..cubicTo(46.7, 326, 63.8, 337, 75.2, 359)..cubicTo(84.7, 381, 117, 394.2, 122.7, 436)..lineTo(-78.7, 436)..cubicTo(-73, 396.4, -46.4, 381, -35, 357.9)..cubicTo(-23.6, 337, -6.5, 326, 18.2, 326)..close(), _Ink.near),
  ],
  ScenePart.tree1 => [
    _Shape(Path()..moveTo(60.9, 389.7)..lineTo(67.1, 389.7)..lineTo(67.9, 402.6)..lineTo(60.1, 402.6)..close(), _Ink.trunk),
    _Shape(Path()..moveTo(64, 355.7)..cubicTo(73.2, 355.7, 76, 364, 78.7, 372.2)..cubicTo(81.5, 379.6, 84.2, 382.4, 82.4, 387.9)..cubicTo(80.6, 393.4, 72.3, 393.4, 64, 393.4)..cubicTo(55.7, 393.4, 46.5, 393.4, 45.6, 387)..cubicTo(44.7, 381.4, 48.4, 377.8, 50.2, 371.3)..cubicTo(53, 363, 55.7, 355.7, 64, 355.7)..close(), _Ink.gold),
    _Shape(Path()..moveTo(71.4, 373.2)..cubicTo(73.2, 376.8, 74.1, 380.5, 73.2, 384.2), _Ink.goldLine, width: 2.9),
  ],
  ScenePart.tree2 => [
    _Shape(Path()..moveTo(21.8, 395.8)..lineTo(30.2, 395.8)..lineTo(31.2, 413.2)..lineTo(20.8, 413.2)..close(), _Ink.trunk),
    _Shape(Path()..moveTo(26, 350)..cubicTo(38.4, 350, 42.1, 361.1, 45.8, 372.3)..cubicTo(49.6, 382.2, 53.3, 385.9, 50.8, 393.4)..cubicTo(48.3, 400.8, 37.2, 400.8, 26, 400.8)..cubicTo(14.8, 400.8, 2.4, 400.8, 1.2, 392.1)..cubicTo(0, 384.7, 4.9, 379.7, 7.4, 371)..cubicTo(11.1, 359.9, 14.8, 350, 26, 350)..close(), _Ink.leaf),
    _Shape(Path()..moveTo(35.9, 373.5)..cubicTo(38.4, 378.5, 39.6, 383.4, 38.4, 388.4), _Ink.leafLine, width: 3.3),
  ],
  ScenePart.tree3 => [
    _Shape(Path()..moveTo(322.6, 388.7)..lineTo(327.4, 388.7)..lineTo(327.9, 398.5)..lineTo(322.1, 398.5)..close(), _Ink.trunk),
    _Shape(Path()..moveTo(325, 362.8)..cubicTo(332, 362.8, 334.1, 369.1, 336.2, 375.4)..cubicTo(338.3, 381, 340.4, 383.1, 339, 387.3)..cubicTo(337.6, 391.5, 331.3, 391.5, 325, 391.5)..cubicTo(318.7, 391.5, 311.7, 391.5, 311, 386.6)..cubicTo(310.3, 382.4, 313.1, 379.6, 314.5, 374.7)..cubicTo(316.6, 368.4, 318.7, 362.8, 325, 362.8)..close(), _Ink.leaf),
    _Shape(Path()..moveTo(330.6, 376.1)..cubicTo(332, 378.9, 332.7, 381.7, 332, 384.5), _Ink.leafLine, width: 2.5),
  ],
  ScenePart.tree4 => [
    _Shape(Path()..moveTo(365.9, 395.2)..lineTo(374.1, 395.2)..lineTo(375, 412)..lineTo(365, 412)..close(), _Ink.trunk),
    _Shape(Path()..moveTo(370, 350.8)..cubicTo(382, 350.8, 385.6, 361.6, 389.2, 372.4)..cubicTo(392.8, 382, 396.4, 385.6, 394, 392.8)..cubicTo(391.6, 400, 380.8, 400, 370, 400)..cubicTo(359.2, 400, 347.2, 400, 346, 391.6)..cubicTo(344.8, 384.4, 349.6, 379.6, 352, 371.2)..cubicTo(355.6, 360.4, 359.2, 350.8, 370, 350.8)..close(), _Ink.leaf),
    _Shape(Path()..moveTo(379.6, 373.6)..cubicTo(382, 378.4, 383.2, 383.2, 382, 388), _Ink.leafLine, width: 3.2),
  ],
};
