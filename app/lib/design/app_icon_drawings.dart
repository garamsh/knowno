// Written by tools/brand/generate.mjs from tools/brand/icons/; run make brand
// after changing one.
// dart format off
part of 'app_icon.dart';

/// The icons, each named as its drawing.
enum AppGlyph {
  alert,
  analysis,
  back,
  calendar,
  camera,
  cardAdd,
  cardKnown,
  cardWrong,
  check,
  chevronDown,
  chevronRight,
  chevronUp,
  close,
  cloze,
  contrast,
  copy,
  down,
  home,
  info,
  left,
  lock,
  minus,
  more,
  moveEarlier,
  moveLater,
  narrower,
  noteAdd,
  notes,
  offline,
  paste,
  pdf,
  person,
  photo,
  photoAdd,
  plug,
  plus,
  question,
  reading,
  reorder,
  right,
  rotate,
  search,
  send,
  senses,
  shorter,
  sound,
  soundBlock,
  spreadsheet,
  sprout,
  stack,
  star,
  stop,
  swipeUp,
  table,
  taller,
  text,
  undo,
  up,
  waiting,
  wider,
  write
}

/// The colours of the icons, light and dark.
enum _IconInk {
  leaf(Color(0xFF3F9A6B), Color(0xFF55B784)),
  coral(Color(0xFFFB7262), Color(0xFFFB7262)),
  paper(Color(0xFFFFFFFF), Color(0xFFFFFFFF)),
  eye(Color(0xFF3B2118), Color(0xFF3B2118)),
  yellow(Color(0xFFF2B84B), Color(0xFFF2B84B)),
  blue(Color(0xFF2547D0), Color(0xFF7C9BFF)),
  clay(Color(0xFFD98C52), Color(0xFFDB9660));

  const _IconInk(this.light, this.dark);

  final Color light;
  final Color dark;
}

/// The shapes of [glyph], built at each call.
List<_IconShape> _shapesOf(AppGlyph glyph) => switch (glyph) {
  AppGlyph.alert => [
    _IconShape(Path()..moveTo(12, 3.4)..arcToPoint(const Offset(12, 20.6), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..arcToPoint(const Offset(12, 3.4), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..close()..moveTo(12, 7.6)..lineTo(12, 12.4), width: 2.6),
    _IconShape(Path()..moveTo(12, 16.2)..lineTo(12.02, 16.2), width: 3),
  ],
  AppGlyph.analysis => [
    _IconShape(Path()..moveTo(1.9, 14.4)..cubicTo(1.9, 12.9, 2.5, 12.4, 3.9, 12.4)..lineTo(5.5, 12.4)..cubicTo(6.9, 12.4, 7.5, 13, 7.5, 14.4)..lineTo(7.5, 19.4)..cubicTo(7.5, 20.8, 6.9, 21.4, 5.5, 21.4)..lineTo(3.9, 21.4)..cubicTo(2.5, 21.4, 1.9, 20.8, 1.9, 19.4)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(9.2, 4.6)..cubicTo(9.2, 3.1, 9.8, 2.6, 11.2, 2.6)..lineTo(12.8, 2.6)..cubicTo(14.2, 2.6, 14.8, 3.2, 14.8, 4.6)..lineTo(14.8, 19.4)..cubicTo(14.8, 20.8, 14.2, 21.4, 12.8, 21.4)..lineTo(11.2, 21.4)..cubicTo(9.8, 21.4, 9.2, 20.8, 9.2, 19.4)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(16.5, 9.6)..cubicTo(16.5, 8.1, 17.1, 7.6, 18.5, 7.6)..lineTo(20.1, 7.6)..cubicTo(21.5, 7.6, 22.1, 8.2, 22.1, 9.6)..lineTo(22.1, 19.4)..cubicTo(22.1, 20.8, 21.5, 21.4, 20.1, 21.4)..lineTo(18.5, 21.4)..cubicTo(17.1, 21.4, 16.5, 20.8, 16.5, 19.4)..close(), ink: _IconInk.coral),
  ],
  AppGlyph.back => [
    _IconShape(Path()..moveTo(14.8, 4.8)..lineTo(7.8, 12)..lineTo(14.8, 19.2), width: 2.6),
  ],
  AppGlyph.calendar => [
    _IconShape(Path()..moveTo(5.4, 4.4)..lineTo(18.6, 4.4)..cubicTo(20.8, 4.4, 21.8, 5.4, 21.8, 7.6)..lineTo(21.8, 8.8)..lineTo(2.2, 8.8)..lineTo(2.2, 7.6)..cubicTo(2.2, 5.4, 3.2, 4.4, 5.4, 4.4)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(2.2, 10.8)..lineTo(21.8, 10.8)..lineTo(21.8, 17.8)..cubicTo(21.8, 20.2, 20.6, 21.4, 18.2, 21.4)..lineTo(5.8, 21.4)..cubicTo(3.4, 21.4, 2.2, 20.2, 2.2, 17.8)..close()..moveTo(6.5, 13.4)..lineTo(8.1, 13.4)..arcToPoint(const Offset(9, 14.3), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(9, 15.5)..arcToPoint(const Offset(8.1, 16.4), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(6.5, 16.4)..arcToPoint(const Offset(5.6, 15.5), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(5.6, 14.3)..arcToPoint(const Offset(6.5, 13.4), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..close()..moveTo(11.2, 13.4)..lineTo(12.8, 13.4)..arcToPoint(const Offset(13.7, 14.3), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(13.7, 15.5)..arcToPoint(const Offset(12.8, 16.4), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(11.2, 16.4)..arcToPoint(const Offset(10.3, 15.5), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(10.3, 14.3)..arcToPoint(const Offset(11.2, 13.4), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..close()..moveTo(15.9, 13.4)..lineTo(17.5, 13.4)..arcToPoint(const Offset(18.4, 14.3), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(18.4, 15.5)..arcToPoint(const Offset(17.5, 16.4), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(15.9, 16.4)..arcToPoint(const Offset(15, 15.5), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..lineTo(15, 14.3)..arcToPoint(const Offset(15.9, 13.4), radius: const Radius.circular(0.9), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(7.6, 2.6)..lineTo(7.6, 5)..moveTo(16.4, 2.6)..lineTo(16.4, 5), ink: _IconInk.coral, width: 2.6),
  ],
  AppGlyph.camera => [
    _IconShape(Path()..moveTo(7.6, 7.2)..lineTo(8.8, 4.6)..cubicTo(9.1, 3.9, 9.7, 3.5, 10.5, 3.5)..lineTo(13.5, 3.5)..cubicTo(14.3, 3.5, 14.9, 3.9, 15.2, 4.6)..lineTo(16.4, 7.2)..close(), ink: _IconInk.clay),
    _IconShape(Path()..moveTo(5.4, 6.2)..quadraticBezierTo(12, 5.85, 18.6, 6.2)..cubicTo(20.58, 6.2, 22.2, 7.82, 22.2, 9.8)..quadraticBezierTo(22.55, 13.4, 22.2, 17)..cubicTo(22.2, 18.98, 20.58, 20.6, 18.6, 20.6)..quadraticBezierTo(12, 20.95, 5.4, 20.6)..cubicTo(3.42, 20.6, 1.8, 18.98, 1.8, 17)..quadraticBezierTo(1.45, 13.4, 1.8, 9.8)..cubicTo(1.8, 7.82, 3.42, 6.2, 5.4, 6.2)..close()..moveTo(7.3, 13.4)..arcToPoint(const Offset(16.7, 13.4), radius: const Radius.circular(4.7), largeArc: true, clockwise: false)..arcToPoint(const Offset(7.3, 13.4), radius: const Radius.circular(4.7), largeArc: true, clockwise: false)..close(), ink: _IconInk.clay),
    _IconShape(Path()..moveTo(9.1, 13.4)..arcToPoint(const Offset(14.9, 13.4), radius: const Radius.circular(2.9), largeArc: true, clockwise: false)..arcToPoint(const Offset(9.1, 13.4), radius: const Radius.circular(2.9), largeArc: true, clockwise: false)..close(), ink: _IconInk.blue),
  ],
  AppGlyph.cardAdd => [
    _IconShape(Path()..moveTo(5.2, 3)..quadraticBezierTo(11.5, 2.6, 17.8, 3)..cubicTo(20.2, 3.1, 21.3, 4.2, 21.4, 6.6)..lineTo(21.4, 12.64)..arcToPoint(const Offset(12.36, 18.4), radius: const Radius.circular(5.9), largeArc: false, clockwise: false)..quadraticBezierTo(8.6, 18.6, 5.2, 18.4)..cubicTo(2.8, 18.3, 1.7, 17.2, 1.6, 14.8)..quadraticBezierTo(1.3, 10.7, 1.6, 6.6)..cubicTo(1.7, 4.2, 2.8, 3.1, 5.2, 3)..close()..moveTo(6.8, 6.8)..lineTo(14.4, 6.8)..arcToPoint(const Offset(14.4, 9.2), radius: const Radius.circular(1.2), largeArc: false, clockwise: true)..lineTo(6.8, 9.2)..arcToPoint(const Offset(6.8, 6.8), radius: const Radius.circular(1.2), largeArc: false, clockwise: true)..close()..moveTo(6.8, 11)..lineTo(9.2, 11)..arcToPoint(const Offset(9.2, 13.4), radius: const Radius.circular(1.2), largeArc: false, clockwise: true)..lineTo(6.8, 13.4)..arcToPoint(const Offset(6.8, 11), radius: const Radius.circular(1.2), largeArc: false, clockwise: true)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(16.75, 14.75)..arcToPoint(const Offset(19.65, 14.75), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(19.65, 16.35)..lineTo(21.25, 16.35)..arcToPoint(const Offset(21.25, 19.25), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(19.65, 19.25)..lineTo(19.65, 20.85)..arcToPoint(const Offset(16.75, 20.85), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(16.75, 19.25)..lineTo(15.15, 19.25)..arcToPoint(const Offset(15.15, 16.35), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(16.75, 16.35)..close(), ink: _IconInk.blue),
  ],
  AppGlyph.cardKnown => [
    _IconShape(Path()..moveTo(5.6, 6.4)..lineTo(5.6, 5.8)..cubicTo(5.6, 4, 6.5, 3, 8.4, 2.8)..lineTo(19.4, 2.8)..cubicTo(21.3, 3, 22.2, 4, 22.2, 5.8)..lineTo(22.2, 13.4)..cubicTo(22.2, 14.8, 21.6, 15.7, 20.6, 16)..cubicTo(20.2, 16.1, 19.9, 15.8, 19.9, 15.4)..lineTo(19.9, 11)..cubicTo(19.9, 8.4, 18.6, 7, 16, 7)..lineTo(6.2, 7)..cubicTo(5.8, 7, 5.6, 6.8, 5.6, 6.4)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(4.6, 8.6)..quadraticBezierTo(10.2, 8.25, 15.8, 8.6)..cubicTo(17.34, 8.6, 18.6, 9.86, 18.6, 11.4)..quadraticBezierTo(18.95, 14.8, 18.6, 18.2)..cubicTo(18.6, 19.74, 17.34, 21, 15.8, 21)..quadraticBezierTo(10.2, 21.35, 4.6, 21)..cubicTo(3.06, 21, 1.8, 19.74, 1.8, 18.2)..quadraticBezierTo(1.45, 14.8, 1.8, 11.4)..cubicTo(1.8, 9.86, 3.06, 8.6, 4.6, 8.6)..close()..moveTo(6, 14.7)..lineTo(7.6, 13.1)..lineTo(9.4, 14.9)..lineTo(13.1, 11.2)..lineTo(14.7, 12.8)..lineTo(9.4, 18.1)..close(), ink: _IconInk.leaf),
  ],
  AppGlyph.cardWrong => [
    _IconShape(Path()..moveTo(5.2, 4.6)..quadraticBezierTo(12, 4.25, 18.8, 4.6)..cubicTo(20.67, 4.6, 22.2, 6.13, 22.2, 8)..quadraticBezierTo(22.55, 12, 22.2, 16)..cubicTo(22.2, 17.87, 20.67, 19.4, 18.8, 19.4)..quadraticBezierTo(12, 19.75, 5.2, 19.4)..cubicTo(3.33, 19.4, 1.8, 17.87, 1.8, 16)..quadraticBezierTo(1.45, 12, 1.8, 8)..cubicTo(1.8, 6.13, 3.33, 4.6, 5.2, 4.6)..close()..moveTo(8.7, 7.2)..lineTo(12, 10.5)..lineTo(15.3, 7.2)..lineTo(16.8, 8.7)..lineTo(13.5, 12)..lineTo(16.8, 15.3)..lineTo(15.3, 16.8)..lineTo(12, 13.5)..lineTo(8.7, 16.8)..lineTo(7.2, 15.3)..lineTo(10.5, 12)..lineTo(7.2, 8.7)..close(), ink: _IconInk.yellow),
  ],
  AppGlyph.check => [
    _IconShape(Path()..moveTo(4.6, 12.8)..lineTo(9.7, 17.8)..lineTo(19.6, 6.8), width: 2.6),
  ],
  AppGlyph.chevronDown => [
    _IconShape(Path()..moveTo(4.8, 9.2)..lineTo(12, 16.2)..lineTo(19.2, 9.2), width: 2.6),
  ],
  AppGlyph.chevronRight => [
    _IconShape(Path()..moveTo(9.2, 4.8)..lineTo(16.2, 12)..lineTo(9.2, 19.2), width: 2.6),
  ],
  AppGlyph.chevronUp => [
    _IconShape(Path()..moveTo(4.8, 14.8)..lineTo(12, 7.8)..lineTo(19.2, 14.8), width: 2.6),
  ],
  AppGlyph.close => [
    _IconShape(Path()..moveTo(5.8, 5.8)..lineTo(18.2, 18.2)..moveTo(18.2, 5.8)..lineTo(5.8, 18.2), width: 2.6),
  ],
  AppGlyph.cloze => [
    _IconShape(Path()..moveTo(3.4, 4.6)..lineTo(20.6, 4.6)..moveTo(3.4, 12)..lineTo(6.4, 12)..moveTo(3.4, 19.4)..lineTo(14, 19.4), ink: _IconInk.blue, width: 2.6),
    _IconShape(Path()..moveTo(12.4, 8.2)..quadraticBezierTo(16, 8.05, 19.6, 8.2)..cubicTo(20.92, 8.2, 22, 9.28, 22, 10.6)..quadraticBezierTo(22.15, 12, 22, 13.4)..cubicTo(22, 14.72, 20.92, 15.8, 19.6, 15.8)..quadraticBezierTo(16, 15.95, 12.4, 15.8)..cubicTo(11.08, 15.8, 10, 14.72, 10, 13.4)..quadraticBezierTo(9.85, 12, 10, 10.6)..cubicTo(10, 9.28, 11.08, 8.2, 12.4, 8.2)..close(), ink: _IconInk.yellow),
  ],
  AppGlyph.contrast => [
    _IconShape(Path()..moveTo(12, 3.8)..arcToPoint(const Offset(12, 20.2), radius: const Radius.circular(8.2), largeArc: true, clockwise: true)..arcToPoint(const Offset(12, 3.8), radius: const Radius.circular(8.2), largeArc: true, clockwise: true)..close(), width: 2.2),
    _IconShape(Path()..moveTo(12, 3.8)..arcToPoint(const Offset(12, 20.2), radius: const Radius.circular(8.2), largeArc: false, clockwise: true)..close()),
  ],
  AppGlyph.copy => [
    _IconShape(Path()..moveTo(11, 8.6)..lineTo(17, 8.6)..cubicTo(18.6, 8.6, 19.6, 9.6, 19.6, 11.2)..lineTo(19.6, 17)..cubicTo(19.6, 18.6, 18.6, 19.6, 17, 19.6)..lineTo(11, 19.6)..cubicTo(9.4, 19.6, 8.4, 18.6, 8.4, 17)..lineTo(8.4, 11.2)..cubicTo(8.4, 9.6, 9.4, 8.6, 11, 8.6)..close()..moveTo(15.6, 8.4)..lineTo(15.6, 7)..cubicTo(15.6, 5.4, 14.6, 4.4, 13, 4.4)..lineTo(7, 4.4)..cubicTo(5.4, 4.4, 4.4, 5.4, 4.4, 7)..lineTo(4.4, 13)..cubicTo(4.4, 14.6, 5.4, 15.6, 7, 15.6)..lineTo(8.2, 15.6), width: 2.2),
  ],
  AppGlyph.down => [
    _IconShape(Path()..moveTo(12, 4)..lineTo(12, 19.6)..moveTo(18.6, 13.2)..lineTo(12, 19.8)..lineTo(5.4, 13.2), width: 2.6),
  ],
  AppGlyph.home => [
    _IconShape(Path()..moveTo(2.3, 17.6)..cubicTo(3.3, 19.9, 6.9, 21, 12, 21)..cubicTo(17.1, 21, 20.7, 19.9, 21.7, 17.6)..cubicTo(22.5, 18.6, 23, 20.2, 23.2, 21.6)..cubicTo(23.4, 22.8, 22.9, 23.3, 21.6, 23.3)..lineTo(2.4, 23.3)..cubicTo(1.1, 23.3, 0.6, 22.8, 0.8, 21.6)..cubicTo(1, 20.2, 1.5, 18.6, 2.3, 17.6)..close(), ink: _IconInk.leaf),
    _IconShape(Path()..moveTo(11.9, 1.6)..cubicTo(15.6, 1.6, 17.6, 4, 18.5, 7.3)..cubicTo(19.1, 9.6, 20.6, 11.9, 20.5, 15)..cubicTo(20.3, 18.7, 17, 19.7, 12, 19.7)..cubicTo(7, 19.7, 3.7, 18.7, 3.5, 15)..cubicTo(3.4, 11.9, 5, 9.7, 5.6, 7.3)..cubicTo(6.4, 3.9, 8.3, 1.6, 11.9, 1.6)..close()..moveTo(6.3, 9.3)..arcToPoint(const Offset(11.5, 9.3), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(6.3, 9.3), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..close()..moveTo(12.8, 8.6)..arcToPoint(const Offset(18, 8.6), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(12.8, 8.6), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(6.3, 9.3)..arcToPoint(const Offset(11.5, 9.3), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(6.3, 9.3), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..close()..moveTo(12.8, 8.6)..arcToPoint(const Offset(18, 8.6), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(12.8, 8.6), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..close(), ink: _IconInk.paper),
    _IconShape(Path()..moveTo(8.15, 8.7)..arcToPoint(const Offset(10.85, 8.7), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..arcToPoint(const Offset(8.15, 8.7), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..close()..moveTo(14.65, 8)..arcToPoint(const Offset(17.35, 8), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..arcToPoint(const Offset(14.65, 8), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..close(), ink: _IconInk.eye),
  ],
  AppGlyph.info => [
    _IconShape(Path()..moveTo(12, 3.4)..arcToPoint(const Offset(12, 20.6), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..arcToPoint(const Offset(12, 3.4), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..close()..moveTo(12, 11.2)..lineTo(12, 16), width: 2.2),
    _IconShape(Path()..moveTo(12, 7.8)..lineTo(12.02, 7.8), width: 2.8),
  ],
  AppGlyph.left => [
    _IconShape(Path()..moveTo(20, 12)..lineTo(4.4, 12)..moveTo(10.8, 18.6)..lineTo(4.2, 12)..lineTo(10.8, 5.4), width: 2.6),
  ],
  AppGlyph.lock => [
    _IconShape(Path()..moveTo(7.4, 8.6)..lineTo(7.4, 7.6)..cubicTo(7.4, 4.7, 9.2, 2.9, 12, 2.9)..cubicTo(14.8, 2.9, 16.6, 4.7, 16.6, 7.6)..lineTo(16.6, 8.6), ink: _IconInk.clay, width: 2.6),
    _IconShape(Path()..moveTo(7, 10.2)..quadraticBezierTo(12, 9.85, 17, 10.2)..cubicTo(18.87, 10.2, 20.4, 11.73, 20.4, 13.6)..quadraticBezierTo(20.75, 16.1, 20.4, 18.6)..cubicTo(20.4, 20.47, 18.87, 22, 17, 22)..quadraticBezierTo(12, 22.35, 7, 22)..cubicTo(5.13, 22, 3.6, 20.47, 3.6, 18.6)..quadraticBezierTo(3.25, 16.1, 3.6, 13.6)..cubicTo(3.6, 11.73, 5.13, 10.2, 7, 10.2)..close()..moveTo(10, 16)..arcToPoint(const Offset(14, 16), radius: const Radius.circular(2), largeArc: true, clockwise: false)..arcToPoint(const Offset(10, 16), radius: const Radius.circular(2), largeArc: true, clockwise: false)..close(), ink: _IconInk.yellow),
  ],
  AppGlyph.minus => [
    _IconShape(Path()..moveTo(4.6, 12)..lineTo(19.4, 12), width: 2.6),
  ],
  AppGlyph.more => [
    _IconShape(Path()..moveTo(5, 12)..lineTo(5.02, 12)..moveTo(12, 12)..lineTo(12.02, 12)..moveTo(19, 12)..lineTo(19.02, 12), width: 4.4),
  ],
  AppGlyph.moveEarlier => [
    _IconShape(Path()..moveTo(20, 12)..lineTo(4.4, 12)..moveTo(10.8, 5.4)..lineTo(4.2, 12)..lineTo(10.8, 18.6), width: 2.6),
  ],
  AppGlyph.moveLater => [
    _IconShape(Path()..moveTo(4, 12)..lineTo(19.6, 12)..moveTo(13.2, 5.4)..lineTo(19.8, 12)..lineTo(13.2, 18.6), width: 2.6),
  ],
  AppGlyph.narrower => [
    _IconShape(Path()..moveTo(1.8, 12)..lineTo(8, 12)..moveTo(4.8, 8.2)..lineTo(8.6, 12)..lineTo(4.8, 15.8)..moveTo(22.2, 12)..lineTo(16, 12)..moveTo(19.2, 8.2)..lineTo(15.4, 12)..lineTo(19.2, 15.8), width: 2.6),
  ],
  AppGlyph.noteAdd => [
    _IconShape(Path()..moveTo(6.6, 3.5)..cubicTo(6.9, 2.4, 7.6, 2, 8.8, 1.9)..cubicTo(12, 1.5, 16.4, 1.5, 19.6, 1.9)..cubicTo(21.2, 2.1, 21.9, 2.9, 21.9, 4.5)..cubicTo(22.1, 8.6, 22.1, 12.6, 21.9, 16.4)..cubicTo(21.8, 17.7, 21.4, 18.5, 20.3, 18.9)..cubicTo(19.6, 19.1, 19.2, 18.8, 19.2, 18.1)..cubicTo(19.4, 14.4, 19.3, 10.9, 19.1, 7.4)..cubicTo(19.1, 4.9, 17.9, 3.7, 15.5, 3.5)..cubicTo(12.9, 3.2, 10.4, 3.2, 7.8, 3.5)..cubicTo(6.9, 3.6, 6.4, 4, 6.6, 3.5)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(4.5, 4.9)..cubicTo(7.9, 4.5, 12, 4.5, 15.3, 4.9)..cubicTo(16.9, 5.1, 17.6, 5.9, 17.6, 7.5)..cubicTo(17.8, 11.6, 17.8, 15.6, 17.6, 19.5)..cubicTo(17.6, 21.1, 16.9, 21.9, 15.3, 22.1)..cubicTo(12, 22.5, 7.9, 22.5, 4.5, 22.1)..cubicTo(2.9, 21.9, 2.2, 21.1, 2.2, 19.5)..cubicTo(2, 15.6, 2, 11.6, 2.2, 7.5)..cubicTo(2.2, 5.9, 2.9, 5.1, 4.5, 4.9)..close()..moveTo(8.65, 9.75)..arcToPoint(const Offset(11.15, 9.75), radius: const Radius.circular(1.25), largeArc: false, clockwise: true)..lineTo(11.15, 12.25)..lineTo(13.65, 12.25)..arcToPoint(const Offset(13.65, 14.75), radius: const Radius.circular(1.25), largeArc: false, clockwise: true)..lineTo(11.15, 14.75)..lineTo(11.15, 17.25)..arcToPoint(const Offset(8.65, 17.25), radius: const Radius.circular(1.25), largeArc: false, clockwise: true)..lineTo(8.65, 14.75)..lineTo(6.15, 14.75)..arcToPoint(const Offset(6.15, 12.25), radius: const Radius.circular(1.25), largeArc: false, clockwise: true)..lineTo(8.65, 12.25)..close(), ink: _IconInk.blue),
  ],
  AppGlyph.notes => [
    _IconShape(Path()..moveTo(6.6, 3.5)..cubicTo(6.9, 2.4, 7.6, 2, 8.8, 1.9)..cubicTo(12, 1.5, 16.4, 1.5, 19.6, 1.9)..cubicTo(21.2, 2.1, 21.9, 2.9, 21.9, 4.5)..cubicTo(22.1, 8.6, 22.1, 12.6, 21.9, 16.4)..cubicTo(21.8, 17.7, 21.4, 18.5, 20.3, 18.9)..cubicTo(19.6, 19.1, 19.2, 18.8, 19.2, 18.1)..cubicTo(19.4, 14.4, 19.3, 10.9, 19.1, 7.4)..cubicTo(19.1, 4.9, 17.9, 3.7, 15.5, 3.5)..cubicTo(12.9, 3.2, 10.4, 3.2, 7.8, 3.5)..cubicTo(6.9, 3.6, 6.4, 4, 6.6, 3.5)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(4.5, 4.9)..cubicTo(7.9, 4.5, 12, 4.5, 15.3, 4.9)..cubicTo(16.9, 5.1, 17.6, 5.9, 17.6, 7.5)..cubicTo(17.8, 11.6, 17.8, 15.6, 17.6, 19.5)..cubicTo(17.6, 21.1, 16.9, 21.9, 15.3, 22.1)..cubicTo(12, 22.5, 7.9, 22.5, 4.5, 22.1)..cubicTo(2.9, 21.9, 2.2, 21.1, 2.2, 19.5)..cubicTo(2, 15.6, 2, 11.6, 2.2, 7.5)..cubicTo(2.2, 5.9, 2.9, 5.1, 4.5, 4.9)..close()..moveTo(6.5, 9.2)..lineTo(13.3, 9.2)..arcToPoint(const Offset(13.3, 11.4), radius: const Radius.circular(1.1), largeArc: false, clockwise: true)..lineTo(6.5, 11.4)..arcToPoint(const Offset(6.5, 9.2), radius: const Radius.circular(1.1), largeArc: false, clockwise: true)..close()..moveTo(6.5, 14.3)..lineTo(10.1, 14.3)..arcToPoint(const Offset(10.1, 16.5), radius: const Radius.circular(1.1), largeArc: false, clockwise: true)..lineTo(6.5, 16.5)..arcToPoint(const Offset(6.5, 14.3), radius: const Radius.circular(1.1), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
  ],
  AppGlyph.offline => [
    _IconShape(Path()..moveTo(10.6, 5)..cubicTo(11.2, 4.8, 11.8, 4.7, 12.4, 4.7)..cubicTo(15.4, 4.7, 17.6, 6.7, 17.9, 9.4)..cubicTo(20, 9.7, 21.4, 11.3, 21.4, 13.3)..cubicTo(21.4, 13.9, 21.3, 14.5, 21, 15)..moveTo(12.2, 17.6)..lineTo(7, 17.6)..cubicTo(4.4, 17.6, 2.6, 15.8, 2.6, 13.4)..cubicTo(2.6, 11.4, 3.9, 9.9, 5.7, 9.5)..moveTo(4.6, 3.8)..lineTo(20, 20.6), width: 2.4),
  ],
  AppGlyph.paste => [
    _IconShape(Path()..moveTo(6.9, 3.6)..lineTo(6.9, 4.6)..cubicTo(6.9, 6.3, 7.7, 7.1, 9.4, 7.1)..lineTo(14.6, 7.1)..cubicTo(16.3, 7.1, 17.1, 6.3, 17.1, 4.6)..lineTo(17.1, 3.6)..cubicTo(19.6, 3.7, 20.6, 4.7, 20.6, 7)..lineTo(20.6, 18.8)..cubicTo(20.6, 21.2, 19.5, 22.3, 17.2, 22.3)..lineTo(6.8, 22.3)..cubicTo(4.5, 22.3, 3.4, 21.2, 3.4, 18.8)..lineTo(3.4, 7)..cubicTo(3.4, 4.7, 4.4, 3.7, 6.9, 3.6)..close()..moveTo(7.5, 9.4)..lineTo(16.5, 9.4)..arcToPoint(const Offset(17.8, 10.7), radius: const Radius.circular(1.3), largeArc: false, clockwise: true)..lineTo(17.8, 18.2)..arcToPoint(const Offset(16.5, 19.5), radius: const Radius.circular(1.3), largeArc: false, clockwise: true)..lineTo(7.5, 19.5)..arcToPoint(const Offset(6.2, 18.2), radius: const Radius.circular(1.3), largeArc: false, clockwise: true)..lineTo(6.2, 10.7)..arcToPoint(const Offset(7.5, 9.4), radius: const Radius.circular(1.3), largeArc: false, clockwise: true)..close(), ink: _IconInk.clay),
    _IconShape(Path()..moveTo(10.1, 1.4)..lineTo(13.9, 1.4)..arcToPoint(const Offset(15.6, 3.1), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..lineTo(15.6, 3.9)..arcToPoint(const Offset(13.9, 5.6), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..lineTo(10.1, 5.6)..arcToPoint(const Offset(8.4, 3.9), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..lineTo(8.4, 3.1)..arcToPoint(const Offset(10.1, 1.4), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(9.2, 12.7)..lineTo(14.8, 12.7)..moveTo(9.2, 16.3)..lineTo(12.4, 16.3), ink: _IconInk.blue, width: 2),
  ],
  AppGlyph.pdf => [
    _IconShape(Path()..moveTo(5.8, 2)..lineTo(12.6, 2)..lineTo(12.6, 7.2)..cubicTo(12.6, 8.9, 13.5, 9.8, 15.2, 9.8)..lineTo(20.4, 9.8)..lineTo(20.4, 19.2)..cubicTo(20.4, 21, 19.4, 22, 17.6, 22)..lineTo(5.8, 22)..cubicTo(4, 22, 3, 21, 3, 19.2)..lineTo(3, 4.8)..cubicTo(3, 3, 4, 2, 5.8, 2)..close()..moveTo(7.55, 12.55)..lineTo(15.85, 12.55)..arcToPoint(const Offset(15.85, 14.85), radius: const Radius.circular(1.15), largeArc: false, clockwise: true)..lineTo(7.55, 14.85)..arcToPoint(const Offset(7.55, 12.55), radius: const Radius.circular(1.15), largeArc: false, clockwise: true)..close()..moveTo(7.55, 16.45)..lineTo(11.85, 16.45)..arcToPoint(const Offset(11.85, 18.75), radius: const Radius.circular(1.15), largeArc: false, clockwise: true)..lineTo(7.55, 18.75)..arcToPoint(const Offset(7.55, 16.45), radius: const Radius.circular(1.15), largeArc: false, clockwise: true)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(14.4, 2.7)..cubicTo(14.4, 2, 15, 1.8, 15.5, 2.3)..lineTo(20, 6.8)..cubicTo(20.5, 7.3, 20.2, 8, 19.5, 8)..lineTo(15.6, 8)..cubicTo(14.8, 8, 14.4, 7.6, 14.4, 6.8)..close(), ink: _IconInk.yellow),
  ],
  AppGlyph.person => [
    _IconShape(Path()..moveTo(7.1, 7)..arcToPoint(const Offset(16.9, 7), radius: const Radius.circular(4.9), largeArc: true, clockwise: false)..arcToPoint(const Offset(7.1, 7), radius: const Radius.circular(4.9), largeArc: true, clockwise: false)..close()),
    _IconShape(Path()..moveTo(12, 13.8)..cubicTo(17.4, 13.8, 21, 16.6, 21, 20.2)..cubicTo(21, 21.6, 20.3, 22.2, 19, 22.2)..lineTo(5, 22.2)..cubicTo(3.7, 22.2, 3, 21.6, 3, 20.2)..cubicTo(3, 16.6, 6.6, 13.8, 12, 13.8)..close()),
  ],
  AppGlyph.photo => [
    _IconShape(Path()..moveTo(5.7, 3.4)..quadraticBezierTo(12, 3.05, 18.3, 3.4)..cubicTo(20.39, 3.4, 22.1, 5.11, 22.1, 7.2)..quadraticBezierTo(22.45, 12, 22.1, 16.8)..cubicTo(22.1, 18.89, 20.39, 20.6, 18.3, 20.6)..quadraticBezierTo(12, 20.95, 5.7, 20.6)..cubicTo(3.61, 20.6, 1.9, 18.89, 1.9, 16.8)..quadraticBezierTo(1.55, 12, 1.9, 7.2)..cubicTo(1.9, 5.11, 3.61, 3.4, 5.7, 3.4)..close()..moveTo(6.2, 6)..lineTo(17.8, 6)..arcToPoint(const Offset(19.5, 7.7), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..lineTo(19.5, 16.5)..arcToPoint(const Offset(17.8, 18.2), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..lineTo(6.2, 18.2)..arcToPoint(const Offset(4.5, 16.5), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..lineTo(4.5, 7.7)..arcToPoint(const Offset(6.2, 6), radius: const Radius.circular(1.7), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(5.9, 17.1)..lineTo(9.3, 12.4)..cubicTo(9.8, 11.7, 10.7, 11.7, 11.2, 12.4)..lineTo(12.9, 14.7)..lineTo(13.9, 13.5)..cubicTo(14.4, 12.9, 15.2, 12.9, 15.7, 13.5)..lineTo(18.2, 17.1)..close(), ink: _IconInk.leaf),
    _IconShape(Path()..moveTo(14.3, 9.2)..arcToPoint(const Offset(17.5, 9.2), radius: const Radius.circular(1.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(14.3, 9.2), radius: const Radius.circular(1.6), largeArc: true, clockwise: false)..close(), ink: _IconInk.yellow),
  ],
  AppGlyph.photoAdd => [
    _IconShape(Path()..moveTo(5.2, 3)..quadraticBezierTo(11.5, 2.6, 17.8, 3)..cubicTo(20.2, 3.1, 21.3, 4.2, 21.4, 6.6)..lineTo(21.4, 12.64)..arcToPoint(const Offset(12.36, 18.4), radius: const Radius.circular(5.9), largeArc: false, clockwise: false)..quadraticBezierTo(8.6, 18.6, 5.2, 18.4)..cubicTo(2.8, 18.3, 1.7, 17.2, 1.6, 14.8)..quadraticBezierTo(1.3, 10.7, 1.6, 6.6)..cubicTo(1.7, 4.2, 2.8, 3.1, 5.2, 3)..close()..moveTo(6, 5.7)..lineTo(17.2, 5.7)..quadraticBezierTo(18.7, 5.7, 18.7, 7.2)..lineTo(18.7, 9.62)..arcToPoint(const Offset(10.43, 15.7), radius: const Radius.circular(8), largeArc: false, clockwise: false)..lineTo(6, 15.7)..quadraticBezierTo(4.4, 15.7, 4.4, 14.1)..lineTo(4.4, 7.3)..quadraticBezierTo(4.4, 5.7, 6, 5.7)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(5.5, 14.6)..lineTo(7.5, 11.3)..cubicTo(7.9, 10.7, 8.5, 10.7, 8.9, 11.3)..lineTo(10.2, 13.3)..lineTo(9.8, 14.6)..close(), ink: _IconInk.leaf),
    _IconShape(Path()..moveTo(13.4, 8)..arcToPoint(const Offset(16.2, 8), radius: const Radius.circular(1.4), largeArc: true, clockwise: false)..arcToPoint(const Offset(13.4, 8), radius: const Radius.circular(1.4), largeArc: true, clockwise: false)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(16.75, 14.75)..arcToPoint(const Offset(19.65, 14.75), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(19.65, 16.35)..lineTo(21.25, 16.35)..arcToPoint(const Offset(21.25, 19.25), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(19.65, 19.25)..lineTo(19.65, 20.85)..arcToPoint(const Offset(16.75, 20.85), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(16.75, 19.25)..lineTo(15.15, 19.25)..arcToPoint(const Offset(15.15, 16.35), radius: const Radius.circular(1.45), largeArc: false, clockwise: true)..lineTo(16.75, 16.35)..close(), ink: _IconInk.coral),
  ],
  AppGlyph.plug => [
    _IconShape(Path()..moveTo(9, 7.4)..lineTo(9, 3.4)..moveTo(15, 7.4)..lineTo(15, 3.4)..moveTo(6.4, 7.6)..lineTo(17.6, 7.6)..lineTo(17.6, 11.2)..cubicTo(17.6, 14.6, 15.2, 16.8, 12, 16.8)..cubicTo(8.8, 16.8, 6.4, 14.6, 6.4, 11.2)..close()..moveTo(12, 16.8)..lineTo(12, 20.8), width: 2.2),
  ],
  AppGlyph.plus => [
    _IconShape(Path()..moveTo(12, 4.6)..lineTo(12, 19.4)..moveTo(4.6, 12)..lineTo(19.4, 12), width: 2.6),
  ],
  AppGlyph.question => [
    _IconShape(Path()..moveTo(12, 3.4)..arcToPoint(const Offset(12, 20.6), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..arcToPoint(const Offset(12, 3.4), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..close()..moveTo(9.6, 9.8)..cubicTo(9.6, 8.2, 10.6, 7.4, 12.1, 7.4)..cubicTo(13.6, 7.4, 14.6, 8.3, 14.6, 9.6)..cubicTo(14.6, 11.4, 12, 11.4, 12, 13.2), width: 2.4),
    _IconShape(Path()..moveTo(12, 16.6)..lineTo(12.02, 16.6), width: 2.8),
  ],
  AppGlyph.reading => [
    _IconShape(Path()..moveTo(12, 3.6)..arcToPoint(const Offset(3.6, 12), radius: const Radius.circular(8.4), largeArc: true, clockwise: true), width: 2.6),
  ],
  AppGlyph.reorder => [
    _IconShape(Path()..moveTo(8.4, 5.4)..lineTo(8.42, 5.4)..moveTo(15.6, 5.4)..lineTo(15.62, 5.4)..moveTo(8.4, 12)..lineTo(8.42, 12)..moveTo(15.6, 12)..lineTo(15.62, 12)..moveTo(8.4, 18.6)..lineTo(8.42, 18.6)..moveTo(15.6, 18.6)..lineTo(15.62, 18.6), width: 3.8),
  ],
  AppGlyph.right => [
    _IconShape(Path()..moveTo(4, 12)..lineTo(19.6, 12)..moveTo(13.2, 5.4)..lineTo(19.8, 12)..lineTo(13.2, 18.6), width: 2.6),
  ],
  AppGlyph.rotate => [
    _IconShape(Path()..moveTo(19.9, 4.2)..lineTo(19.9, 9.4)..lineTo(14.7, 9.4)..moveTo(19.4, 9.2)..cubicTo(18.1, 6.2, 15.4, 4.2, 12.1, 4.2)..cubicTo(7.7, 4.2, 4.2, 7.7, 4.2, 12)..cubicTo(4.2, 16.3, 7.7, 19.8, 12.1, 19.8)..cubicTo(15.1, 19.8, 17.6, 18.3, 18.9, 16), width: 2.6),
  ],
  AppGlyph.search => [
    _IconShape(Path()..moveTo(10.6, 3.4)..cubicTo(14.9, 3.4, 17.7, 6.3, 17.7, 10.6)..cubicTo(17.7, 14.9, 14.9, 17.7, 10.6, 17.7)..cubicTo(6.3, 17.7, 3.4, 14.9, 3.4, 10.6)..cubicTo(3.4, 6.3, 6.3, 3.4, 10.6, 3.4)..close()..moveTo(16.2, 16.2)..lineTo(20.6, 20.6), width: 2.6),
  ],
  AppGlyph.send => [
    _IconShape(Path()..moveTo(4.4, 4.6)..lineTo(20.8, 12)..lineTo(4.4, 19.4)..lineTo(5.6, 14.1)..lineTo(12.6, 12)..lineTo(5.6, 9.9)..close()),
    _IconShape(Path()..moveTo(4.4, 4.6)..lineTo(20.8, 12)..lineTo(4.4, 19.4)..lineTo(5.6, 14.1)..lineTo(12.6, 12)..lineTo(5.6, 9.9)..close(), width: 2),
  ],
  AppGlyph.senses => [
    _IconShape(Path()..moveTo(2, 5.4)..arcToPoint(const Offset(6.8, 5.4), radius: const Radius.circular(2.4), largeArc: true, clockwise: false)..arcToPoint(const Offset(2, 5.4), radius: const Radius.circular(2.4), largeArc: true, clockwise: false)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(2, 12)..arcToPoint(const Offset(6.8, 12), radius: const Radius.circular(2.4), largeArc: true, clockwise: false)..arcToPoint(const Offset(2, 12), radius: const Radius.circular(2.4), largeArc: true, clockwise: false)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(2, 18.6)..arcToPoint(const Offset(6.8, 18.6), radius: const Radius.circular(2.4), largeArc: true, clockwise: false)..arcToPoint(const Offset(2, 18.6), radius: const Radius.circular(2.4), largeArc: true, clockwise: false)..close(), ink: _IconInk.leaf),
    _IconShape(Path()..moveTo(10.4, 5.4)..lineTo(20.6, 5.4)..moveTo(10.4, 12)..lineTo(20.6, 12)..moveTo(10.4, 18.6)..lineTo(17, 18.6), ink: _IconInk.blue, width: 2.6),
  ],
  AppGlyph.shorter => [
    _IconShape(Path()..moveTo(12, 1.8)..lineTo(12, 8)..moveTo(15.8, 4.8)..lineTo(12, 8.6)..lineTo(8.2, 4.8)..moveTo(12, 22.2)..lineTo(12, 16)..moveTo(15.8, 19.2)..lineTo(12, 15.4)..lineTo(8.2, 19.2), width: 2.6),
  ],
  AppGlyph.sound => [
    _IconShape(Path()..moveTo(11.6, 3.9)..cubicTo(12.5, 3.1, 13.4, 3.5, 13.4, 4.7)..lineTo(13.4, 19.3)..cubicTo(13.4, 20.5, 12.5, 20.9, 11.6, 20.1)..lineTo(7.4, 16.4)..lineTo(4.6, 16.4)..cubicTo(2.9, 16.4, 2, 15.5, 2, 13.8)..lineTo(2, 10.2)..cubicTo(2, 8.5, 2.9, 7.6, 4.6, 7.6)..lineTo(7.4, 7.6)..close()),
    _IconShape(Path()..moveTo(17, 8.8)..cubicTo(18.6, 10.6, 18.6, 13.4, 17, 15.2)..moveTo(20, 5.6)..cubicTo(23, 9.2, 23, 14.8, 20, 18.4), width: 2.3),
  ],
  AppGlyph.soundBlock => [
    _IconShape(Path()..moveTo(3.4, 10.4)..lineTo(3.4, 13.6)..moveTo(20.6, 10.4)..lineTo(20.6, 13.6), ink: _IconInk.yellow, width: 2.6),
    _IconShape(Path()..moveTo(7.7, 7.2)..lineTo(7.7, 16.8)..moveTo(16.3, 7.2)..lineTo(16.3, 16.8), ink: _IconInk.leaf, width: 2.6),
    _IconShape(Path()..moveTo(12, 3.6)..lineTo(12, 20.4), ink: _IconInk.leaf, width: 2.6),
  ],
  AppGlyph.spreadsheet => [
    _IconShape(Path()..moveTo(5.6, 3)..quadraticBezierTo(12, 2.65, 18.4, 3)..cubicTo(20.38, 3, 22, 4.62, 22, 6.6)..quadraticBezierTo(22.35, 12, 22, 17.4)..cubicTo(22, 19.38, 20.38, 21, 18.4, 21)..quadraticBezierTo(12, 21.35, 5.6, 21)..cubicTo(3.62, 21, 2, 19.38, 2, 17.4)..quadraticBezierTo(1.65, 12, 2, 6.6)..cubicTo(2, 4.62, 3.62, 3, 5.6, 3)..close()..moveTo(5.8, 8.8)..lineTo(9.8, 8.8)..arcToPoint(const Offset(10.8, 9.8), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(10.8, 11.4)..arcToPoint(const Offset(9.8, 12.4), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(5.8, 12.4)..arcToPoint(const Offset(4.8, 11.4), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(4.8, 9.8)..arcToPoint(const Offset(5.8, 8.8), radius: const Radius.circular(1), largeArc: false, clockwise: true)..close()..moveTo(14.2, 8.8)..lineTo(18.2, 8.8)..arcToPoint(const Offset(19.2, 9.8), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(19.2, 11.4)..arcToPoint(const Offset(18.2, 12.4), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(14.2, 12.4)..arcToPoint(const Offset(13.2, 11.4), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(13.2, 9.8)..arcToPoint(const Offset(14.2, 8.8), radius: const Radius.circular(1), largeArc: false, clockwise: true)..close()..moveTo(5.8, 14.6)..lineTo(9.8, 14.6)..arcToPoint(const Offset(10.8, 15.6), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(10.8, 17.2)..arcToPoint(const Offset(9.8, 18.2), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(5.8, 18.2)..arcToPoint(const Offset(4.8, 17.2), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(4.8, 15.6)..arcToPoint(const Offset(5.8, 14.6), radius: const Radius.circular(1), largeArc: false, clockwise: true)..close()..moveTo(14.2, 14.6)..lineTo(18.2, 14.6)..arcToPoint(const Offset(19.2, 15.6), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(19.2, 17.2)..arcToPoint(const Offset(18.2, 18.2), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(14.2, 18.2)..arcToPoint(const Offset(13.2, 17.2), radius: const Radius.circular(1), largeArc: false, clockwise: true)..lineTo(13.2, 15.6)..arcToPoint(const Offset(14.2, 14.6), radius: const Radius.circular(1), largeArc: false, clockwise: true)..close(), ink: _IconInk.leaf),
  ],
  AppGlyph.sprout => [
    _IconShape(Path()..moveTo(12, 20.4)..lineTo(12, 12.6), ink: _IconInk.leaf, width: 2.6),
    _IconShape(Path()..moveTo(11.6, 13.4)..cubicTo(6.6, 13.6, 2.6, 11, 2.2, 6.6)..cubicTo(2, 4.8, 3.2, 3.8, 5, 4)..cubicTo(9.4, 4.4, 12, 8, 11.6, 13.4)..close(), ink: _IconInk.leaf),
    _IconShape(Path()..moveTo(13, 11.4)..cubicTo(12.8, 7, 15.4, 3.6, 19.6, 3)..cubicTo(21.4, 2.8, 22.4, 3.8, 22.2, 5.6)..cubicTo(21.6, 9.6, 18, 12, 13, 11.4)..close(), ink: _IconInk.leaf),
    _IconShape(Path()..moveTo(5.4, 21)..lineTo(18.6, 21), ink: _IconInk.clay, width: 2.6),
  ],
  AppGlyph.stack => [
    _IconShape(Path()..moveTo(6.4, 7.2)..lineTo(14.4, 7.2)..cubicTo(15.9, 7.2, 16.8, 8.1, 16.8, 9.6)..lineTo(16.8, 18)..cubicTo(16.8, 19.5, 15.9, 20.4, 14.4, 20.4)..lineTo(6.4, 20.4)..cubicTo(4.9, 20.4, 4, 19.5, 4, 18)..lineTo(4, 9.6)..cubicTo(4, 8.1, 4.9, 7.2, 6.4, 7.2)..close()..moveTo(8, 6.6)..cubicTo(8.2, 4.6, 9.1, 3.6, 10.8, 3.6)..lineTo(17.6, 3.6)..cubicTo(19.3, 3.6, 20.4, 4.7, 20.4, 6.4)..lineTo(20.4, 14)..cubicTo(20.4, 15.6, 19.6, 16.6, 17.6, 16.8), width: 2.2),
  ],
  AppGlyph.star => [
    _IconShape(Path()..moveTo(12, 3.8)..lineTo(14.4, 8.9)..lineTo(20, 9.6)..lineTo(15.9, 13.4)..lineTo(17, 19)..lineTo(12, 16.2)..lineTo(7, 19)..lineTo(8.1, 13.4)..lineTo(4, 9.6)..lineTo(9.6, 8.9)..close(), width: 2.2),
  ],
  AppGlyph.stop => [
    _IconShape(Path()..moveTo(8.4, 5)..quadraticBezierTo(12, 4.7, 15.6, 5)..cubicTo(17.47, 5, 19, 6.53, 19, 8.4)..quadraticBezierTo(19.3, 12, 19, 15.6)..cubicTo(19, 17.47, 17.47, 19, 15.6, 19)..quadraticBezierTo(12, 19.3, 8.4, 19)..cubicTo(6.53, 19, 5, 17.47, 5, 15.6)..quadraticBezierTo(4.7, 12, 5, 8.4)..cubicTo(5, 6.53, 6.53, 5, 8.4, 5)..close()),
  ],
  AppGlyph.swipeUp => [
    _IconShape(Path()..moveTo(12, 20.2)..lineTo(12, 4.4)..moveTo(5.4, 10.8)..lineTo(12, 4.2)..lineTo(18.6, 10.8), width: 2.6),
  ],
  AppGlyph.table => [
    _IconShape(Path()..moveTo(4.2, 3)..quadraticBezierTo(5.6, 2.8, 7, 3)..cubicTo(8.21, 3, 9.2, 3.99, 9.2, 5.2)..quadraticBezierTo(9.4, 12, 9.2, 18.8)..cubicTo(9.2, 20.01, 8.21, 21, 7, 21)..quadraticBezierTo(5.6, 21.2, 4.2, 21)..cubicTo(2.99, 21, 2, 20.01, 2, 18.8)..quadraticBezierTo(1.8, 12, 2, 5.2)..cubicTo(2, 3.99, 2.99, 3, 4.2, 3)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(12.7, 3)..lineTo(20.5, 3)..arcToPoint(const Offset(22, 4.5), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(22, 6.2)..arcToPoint(const Offset(20.5, 7.7), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(12.7, 7.7)..arcToPoint(const Offset(11.2, 6.2), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(11.2, 4.5)..arcToPoint(const Offset(12.7, 3), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(12.7, 9.65)..lineTo(20.5, 9.65)..arcToPoint(const Offset(22, 11.15), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(22, 12.85)..arcToPoint(const Offset(20.5, 14.35), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(12.7, 14.35)..arcToPoint(const Offset(11.2, 12.85), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(11.2, 11.15)..arcToPoint(const Offset(12.7, 9.65), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
    _IconShape(Path()..moveTo(12.7, 16.3)..lineTo(20.5, 16.3)..arcToPoint(const Offset(22, 17.8), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(22, 19.5)..arcToPoint(const Offset(20.5, 21), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(12.7, 21)..arcToPoint(const Offset(11.2, 19.5), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..lineTo(11.2, 17.8)..arcToPoint(const Offset(12.7, 16.3), radius: const Radius.circular(1.5), largeArc: false, clockwise: true)..close(), ink: _IconInk.blue),
  ],
  AppGlyph.taller => [
    _IconShape(Path()..moveTo(12, 3.6)..lineTo(12, 20.4)..moveTo(16.6, 8)..lineTo(12, 3.4)..lineTo(7.4, 8)..moveTo(16.6, 16)..lineTo(12, 20.6)..lineTo(7.4, 16), width: 2.6),
  ],
  AppGlyph.text => [
    _IconShape(Path()..moveTo(5, 8)..lineTo(5, 5.2)..lineTo(19, 5.2)..lineTo(19, 8)..moveTo(12, 5.2)..lineTo(12, 19)..moveTo(9.2, 19)..lineTo(14.8, 19), ink: _IconInk.blue, width: 2.8),
  ],
  AppGlyph.undo => [
    _IconShape(Path()..moveTo(8.8, 4.4)..lineTo(4, 9.2)..lineTo(8.8, 14)..moveTo(4.4, 9.2)..lineTo(14, 9.2)..cubicTo(17.6, 9.2, 20, 11.5, 20, 14.6)..cubicTo(20, 17.7, 17.6, 20, 14, 20)..lineTo(9.6, 20), width: 2.6),
  ],
  AppGlyph.up => [
    _IconShape(Path()..moveTo(12, 20)..lineTo(12, 4.4)..moveTo(5.4, 10.8)..lineTo(12, 4.2)..lineTo(18.6, 10.8), width: 2.6),
  ],
  AppGlyph.waiting => [
    _IconShape(Path()..moveTo(12, 3.4)..arcToPoint(const Offset(12, 20.6), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..arcToPoint(const Offset(12, 3.4), radius: const Radius.circular(8.6), largeArc: true, clockwise: true)..close()..moveTo(12, 7.8)..lineTo(12, 12.4)..lineTo(15, 14.2), width: 2.6),
  ],
  AppGlyph.wider => [
    _IconShape(Path()..moveTo(3.6, 12)..lineTo(20.4, 12)..moveTo(8, 7.4)..lineTo(3.4, 12)..lineTo(8, 16.6)..moveTo(16, 7.4)..lineTo(20.6, 12)..lineTo(16, 16.6), width: 2.6),
  ],
  AppGlyph.write => [
    _IconShape(Path()..moveTo(13.7, 5)..lineTo(19, 10.3)..lineTo(9.2, 20.1)..cubicTo(8.9, 20.4, 8.5, 20.6, 8.1, 20.7)..lineTo(3.9, 21.6)..cubicTo(2.9, 21.8, 2.2, 21.1, 2.4, 20.1)..lineTo(3.3, 15.9)..cubicTo(3.4, 15.5, 3.6, 15.1, 3.9, 14.8)..close(), ink: _IconInk.yellow),
    _IconShape(Path()..moveTo(15, 3.7)..lineTo(16.3, 2.4)..cubicTo(17.4, 1.3, 18.9, 1.3, 20, 2.4)..lineTo(21.6, 4)..cubicTo(22.7, 5.1, 22.7, 6.6, 21.6, 7.7)..lineTo(20.3, 9)..close(), ink: _IconInk.coral),
    _IconShape(Path()..moveTo(15, 20.9)..lineTo(21, 20.9), ink: _IconInk.blue, width: 2.6),
  ],
};

/// The shapes [glyph] draws in one colour, where they are not its own.
List<_IconShape>? _oneColourShapesOf(AppGlyph glyph) => switch (glyph) {
  AppGlyph.home => [
    _IconShape(Path()..moveTo(2.3, 17.6)..cubicTo(3.3, 19.9, 6.9, 21, 12, 21)..cubicTo(17.1, 21, 20.7, 19.9, 21.7, 17.6)..cubicTo(22.5, 18.6, 23, 20.2, 23.2, 21.6)..cubicTo(23.4, 22.8, 22.9, 23.3, 21.6, 23.3)..lineTo(2.4, 23.3)..cubicTo(1.1, 23.3, 0.6, 22.8, 0.8, 21.6)..cubicTo(1, 20.2, 1.5, 18.6, 2.3, 17.6)..close()),
    _IconShape(Path()..moveTo(11.9, 1.6)..cubicTo(15.6, 1.6, 17.6, 4, 18.5, 7.3)..cubicTo(19.1, 9.6, 20.6, 11.9, 20.5, 15)..cubicTo(20.3, 18.7, 17, 19.7, 12, 19.7)..cubicTo(7, 19.7, 3.7, 18.7, 3.5, 15)..cubicTo(3.4, 11.9, 5, 9.7, 5.6, 7.3)..cubicTo(6.4, 3.9, 8.3, 1.6, 11.9, 1.6)..close()..moveTo(6.3, 9.3)..arcToPoint(const Offset(11.5, 9.3), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(6.3, 9.3), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..close()..moveTo(12.8, 8.6)..arcToPoint(const Offset(18, 8.6), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..arcToPoint(const Offset(12.8, 8.6), radius: const Radius.circular(2.6), largeArc: true, clockwise: false)..close()),
    _IconShape(Path()..moveTo(8.15, 8.7)..arcToPoint(const Offset(10.85, 8.7), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..arcToPoint(const Offset(8.15, 8.7), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..close()..moveTo(14.65, 8)..arcToPoint(const Offset(17.35, 8), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..arcToPoint(const Offset(14.65, 8), radius: const Radius.circular(1.35), largeArc: true, clockwise: false)..close()),
  ],
  _ => null,
};
