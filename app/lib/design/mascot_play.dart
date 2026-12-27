import 'dart:math' as math;
import 'dart:ui';

/// The face the mascot makes while it is played with.
enum MascotMood {
  /// As it stands, a hand at its chin.
  still,

  /// While pressed, and after a tap.
  smiling,

  /// After every third tap.
  surprised,
}

/// What being played with changes in the mascot's drawing at one moment, in
/// units of its 1024 square.
final class MascotPlayPose {
  const MascotPlayPose({
    required this.mood,
    required this.squash,
    required this.lean,
    required this.rise,
    required this.left,
    required this.right,
    required this.face,
  });

  /// The drawing as it stands.
  static const still = MascotPlayPose(
    mood: MascotMood.still,
    squash: 0,
    lean: 0,
    rise: 0,
    left: Offset.zero,
    right: Offset.zero,
    face: Offset.zero,
  );

  final MascotMood mood;

  /// How far the body gives: pressed down where above 0, stretched below.
  final double squash;

  /// How far the body leans to the right, in degrees.
  final double lean;

  /// How far the whole mascot is off the ground, 0 or below as y runs down.
  final double rise;

  /// How far each eye's pupil is from where it rests.
  final Offset left, right;

  /// How far the face is from where it rests.
  final Offset face;

  /// The body's scale about [MascotPlay.foot].
  double get width => 1 + squash * 0.75;
  double get height => 1 - squash;

  /// The eyes' scale about their centres.
  double get eye => mood == MascotMood.surprised ? 1.12 : 1;

  /// How far the pupil of the eye at [centre] is from where it rests.
  Offset lookOf(Offset centre) =>
      centre == MascotPlay.leftEye.centre ? left : right;
}

/// How the mascot moves while it is played with (ADR 0341): it looks at a
/// finger, gives and leans under one that presses it, and answers a tap with a
/// hop, a sway or a surprise in turn, on springs that bring it back.
///
/// `mascot-play.ts` moves the web's the same way, and both are held to
/// supabase/fixtures/mascot-play/play.json.
final class MascotPlay {
  /// What the body gives and leans about: between its feet.
  static const foot = Offset(512, 958);

  /// Each eye's centre, and where its pupil rests from it.
  static const leftEye = (centre: Offset(360, 414), rest: Offset(28, -34));
  static const rightEye = (centre: Offset(625, 358), rest: Offset(27, -32));

  /// How long it looks on after the finger last moved, and how long the mood
  /// of a tap holds, in seconds.
  static const _looksFor = 2.5;
  static const _moodFor = 1.7;

  /// The longest step its springs are moved by, in seconds.
  static const _stride = 0.008;

  /// The finger, where it has been on the screen, and how long ago it moved.
  Offset? _finger;
  var _since = double.infinity;
  var _pressed = false;
  var _mood = MascotMood.still;
  var _moodLeft = 0.0;
  var _taps = 0;

  var _squash = 0.0, _squashSpeed = 0.0;
  var _lean = 0.0, _leanSpeed = 0.0;
  var _rise = 0.0, _riseSpeed = 0.0;
  var _left = Offset.zero, _right = Offset.zero;
  var _face = Offset.zero;

  /// Whether it is pressed or surprised, when it does not blink.
  bool get awake => _pressed || _mood == MascotMood.surprised;

  /// The finger is at [at], or moved there.
  void follow(Offset at) {
    _finger = at;
    _since = 0;
  }

  /// A finger presses the mascot at [at].
  void press(Offset at) {
    follow(at);
    _pressed = true;
    _mood = MascotMood.smiling;
  }

  /// The finger that pressed lifts: a [tap] is answered by a hop, a sway and a
  /// surprise in turn, and a press taken away only by the smile.
  void release({bool tap = true}) {
    if (!_pressed) return;
    _pressed = false;
    _moodLeft = _moodFor;
    if (!tap) return;
    _taps++;
    switch (_taps % 3) {
      case 1:
        _riseSpeed = -1500;
      case 2:
        _leanSpeed = 520;
      default:
        _mood = MascotMood.surprised;
        _riseSpeed = -900;
        _squashSpeed = -6;
    }
  }

  /// Puts it back as it stands, at once.
  void rest() {
    _finger = null;
    _since = double.infinity;
    _pressed = false;
    _mood = MascotMood.still;
    _moodLeft = 0;
    _squash = _squashSpeed = _lean = _leanSpeed = _rise = _riseSpeed = 0;
    _left = _right = _face = Offset.zero;
  }

  /// Moves it on by [seconds]; a frame longer than a twentieth of a second
  /// counts as one.
  void step(double seconds) {
    final time = seconds.clamp(0.0, 0.05);
    final strides = (time / _stride).ceil();
    for (var i = 0; i < strides; i++) {
      _stepBy(time / strides);
    }
  }

  void _stepBy(double dt) {
    _since += dt;
    if (!_pressed && _mood != MascotMood.still) {
      _moodLeft -= dt;
      if (_moodLeft <= 0) _mood = MascotMood.still;
    }
    final finger = _finger;
    final at = finger != null && (_pressed || _since < _looksFor)
        ? finger
        : null;

    final pupils = 1 - math.exp(-16 * dt);
    _left += (_look(leftEye, at, 10) - _left) * pupils;
    _right += (_look(rightEye, at, -10) - _right) * pupils;
    final shift = Offset(
      (_left.dx * 0.7).clamp(-22.0, 22.0),
      (_left.dy * 0.45).clamp(-14.0, 14.0),
    );
    _face += (shift - _face) * (1 - math.exp(-12 * dt));

    final lean = switch (at) {
      null => 0.0,
      Offset(:final dx) when _pressed => ((dx - 512) / 40).clamp(-15.0, 15.0),
      Offset(:final dx) => ((dx - 512) / 260).clamp(-4.0, 4.0),
    };
    final squash = _pressed && at != null
        ? 0.17 + ((at.dy - 450) / 5000).clamp(-0.09, 0.09)
        : 0.0;
    _squashSpeed += ((squash - _squash) * 330 - _squashSpeed * 11) * dt;
    _squash += _squashSpeed * dt;
    _leanSpeed += ((lean - _lean) * 230 - _leanSpeed * 8) * dt;
    _lean += _leanSpeed * dt;
    if (_rise < 0 || _riseSpeed < 0) {
      _riseSpeed += 6200 * dt;
      _rise += _riseSpeed * dt;
      if (_rise >= 0) {
        _squashSpeed += math.min(5, _riseSpeed / 330);
        _rise = _riseSpeed = 0;
      }
    }
  }

  /// How far [eye]'s pupil goes from where it rests: towards the finger [at],
  /// or, with none to look at, [ahead] of the eye's centre while the mood
  /// holds.
  Offset _look(({Offset centre, Offset rest}) eye, Offset? at, double ahead) {
    if (at == null) {
      return _mood == MascotMood.still
          ? Offset.zero
          : Offset(ahead, 0) - eye.rest;
    }
    final to = at - eye.centre;
    final far = to.distance;
    if (far == 0) return -eye.rest;
    final reach = _mood == MascotMood.surprised ? 50.0 : 36.0;
    return to / far * math.min(reach, far * 0.25) - eye.rest;
  }

  /// How it is drawn now. A hop presses the body together a little in the air.
  MascotPlayPose get pose => MascotPlayPose(
    mood: _mood,
    squash: (_squash + math.min(0.09, -_rise / 2600)).clamp(-0.34, 0.34),
    lean: _lean,
    rise: _rise,
    left: _left,
    right: _right,
    face: _face,
  );
}
