/** A point on the mascot's drawing, in units of its 1024 square. */
export type Point = { x: number; y: number };

/**
 * The face the mascot makes while it is played with: `still`, as it stands, a hand at its chin;
 * `smiling`, while pressed and after a tap; `surprised`, after every third tap.
 */
export type MascotMood = "still" | "smiling" | "surprised";

/** What being played with changes in the mascot's drawing at one moment, in units of its 1024 square. */
export type MascotPlayPose = {
  mood: MascotMood;
  /** The body's scale about `foot`. */
  width: number;
  height: number;
  /** How far the body leans to the right, in degrees. */
  lean: number;
  /** How far the whole mascot is off the ground, 0 or below as y runs down. */
  rise: number;
  /** How far each eye's pupil, and the face, are from where they rest. */
  left: Point;
  right: Point;
  face: Point;
};

/** What the body gives and leans about: between its feet. */
export const foot: Point = { x: 512, y: 958 };

/** An eye's centre, and where its pupil rests from it. */
type Eye = { centre: Point; rest: Point };

/** What differs between the mascots that are played with (ADR 0391). */
type Player = {
  leftEye: Eye;
  rightEye: Eye;
  /** Whether every third tap is answered by a surprise. */
  surprises: boolean;
  /** Whether its pupils rest looking up, so a smile brings them ahead. */
  looksUp: boolean;
  /** Whether its eyes are shut until it is pressed. */
  dozes: boolean;
};

const eye = (x: number, y: number, restX: number, restY: number): Eye => ({
  centre: { x, y },
  rest: { x: restX, y: restY },
});

export const mascotPlayers = {
  thinking: {
    leftEye: eye(360, 414, 28, -34),
    rightEye: eye(625, 358, 27, -32),
    surprises: true,
    looksUp: true,
    dozes: false,
  },
  happy: {
    leftEye: eye(358, 400, 14, 2),
    rightEye: eye(658, 400, -14, 2),
    surprises: false,
    looksUp: false,
    dozes: false,
  },
  sleepy: {
    leftEye: eye(324, 535, 14, 2),
    rightEye: eye(609, 535, -14, 2),
    surprises: false,
    looksUp: false,
    dozes: true,
  },
} satisfies Record<string, Player>;

export type MascotPlayer = keyof typeof mascotPlayers;

/** How long it looks on after the finger last moved, and a tap's mood holds, in seconds. */
const looksFor = 2.5;
const moodFor = 1.7;

/** The longest step its springs are moved by, in seconds. */
const stride = 0.008;

const zero: Point = { x: 0, y: 0 };
const clamp = (value: number, low: number, high: number) => Math.min(high, Math.max(low, value));
const towards = (from: Point, to: Point, share: number): Point => ({
  x: from.x + (to.x - from.x) * share,
  y: from.y + (to.y - from.y) * share,
});

/**
 * How the mascot moves while it is played with (ADR 0391): it looks at a finger, gives and leans
 * under one that presses it, and answers a tap with a hop, a sway or, for the thinking one, a
 * surprise in turn, on springs that bring it back.
 *
 * The app's `MascotPlay` moves the phone's the same way, and both are held to
 * supabase/fixtures/mascot-play/play.json.
 */
export class MascotPlay {
  private readonly player: Player;

  constructor(player: MascotPlayer = "thinking") {
    this.player = mascotPlayers[player];
  }

  /** The finger, where it has been on the screen, and how long ago it moved. */
  private finger: Point | null = null;
  private since = Infinity;
  private pressed = false;
  private mood: MascotMood = "still";
  private moodLeft = 0;
  private taps = 0;

  private squash = 0;
  private squashSpeed = 0;
  private lean = 0;
  private leanSpeed = 0;
  private rise = 0;
  private riseSpeed = 0;
  private left = zero;
  private right = zero;
  private face = zero;

  /** Whether it is pressed or surprised, when it does not blink. */
  get awake(): boolean {
    return this.pressed || this.mood === "surprised";
  }

  /** Whether nothing moves it any more, so no frame needs drawing until it is played with again. */
  get settled(): boolean {
    const still = (...values: number[]) => values.every((value) => Math.abs(value) < 0.001);
    return (
      !this.pressed &&
      this.mood === "still" &&
      this.since >= looksFor &&
      still(this.squash, this.squashSpeed, this.lean, this.leanSpeed, this.rise, this.riseSpeed) &&
      [this.left, this.right, this.face].every(({ x, y }) => Math.hypot(x, y) < 0.05)
    );
  }

  get isPressed(): boolean {
    return this.pressed;
  }

  /** The finger is at [at], or moved there. A dozing one not yet woken does not notice. */
  follow(at: Point): void {
    if (this.player.dozes && !this.pressed && this.mood === "still") return;
    this.finger = at;
    this.since = 0;
  }

  /** A finger presses the mascot at [at]. */
  press(at: Point): void {
    this.pressed = true;
    this.mood = "smiling";
    this.follow(at);
  }

  /**
   * The finger that pressed lifts: a [tap] is answered by a hop, a sway and, where it surprises, a
   * surprise in turn, and a press taken away only by the smile. One already off the ground or
   * leaning far is not thrown again, so quick taps do not pile up.
   */
  release(tap = true): void {
    if (!this.pressed) return;
    this.pressed = false;
    this.moodLeft = moodFor;
    if (!tap) return;
    this.taps += 1;
    const grounded = this.rise === 0;
    const turn = this.taps % (this.player.surprises ? 3 : 2);
    if (turn === 1) {
      if (grounded) this.riseSpeed = -1500;
    } else if (turn === 2 || !this.player.surprises) {
      if (Math.abs(this.lean) < 8) this.leanSpeed = 520;
    } else {
      this.mood = "surprised";
      if (grounded) {
        this.riseSpeed = -900;
        this.squashSpeed = -6;
      }
    }
  }

  /** Moves it on by [seconds]; a frame longer than a twentieth of a second counts as one. */
  step(seconds: number): void {
    const time = clamp(seconds, 0, 0.05);
    const strides = Math.ceil(time / stride);
    for (let i = 0; i < strides; i += 1) this.stepBy(time / strides);
  }

  private stepBy(dt: number): void {
    this.since += dt;
    if (!this.pressed && this.mood !== "still") {
      this.moodLeft -= dt;
      if (this.moodLeft <= 0) this.mood = "still";
    }
    const watching = this.since < looksFor && (!this.player.dozes || this.mood !== "still");
    const at = this.pressed || watching ? this.finger : null;

    const pupils = 1 - Math.exp(-16 * dt);
    this.left = towards(this.left, this.look(this.player.leftEye, at, 10), pupils);
    this.right = towards(this.right, this.look(this.player.rightEye, at, -10), pupils);
    const shift = {
      x: clamp(this.left.x * 0.7, -22, 22),
      y: clamp(this.left.y * 0.45, -14, 14),
    };
    this.face = towards(this.face, shift, 1 - Math.exp(-12 * dt));

    let lean = 0;
    if (at) {
      lean = this.pressed ? clamp((at.x - 512) / 40, -15, 15) : clamp((at.x - 512) / 260, -4, 4);
    }
    const squash = this.pressed && at ? 0.17 + clamp((at.y - 450) / 5000, -0.09, 0.09) : 0;
    this.squashSpeed += ((squash - this.squash) * 330 - this.squashSpeed * 11) * dt;
    this.squash += this.squashSpeed * dt;
    this.leanSpeed += ((lean - this.lean) * 230 - this.leanSpeed * 8) * dt;
    this.lean += this.leanSpeed * dt;
    if (this.rise < 0 || this.riseSpeed < 0) {
      this.riseSpeed += 6200 * dt;
      this.rise += this.riseSpeed * dt;
      if (this.rise >= 0) {
        this.squashSpeed += Math.min(5, this.riseSpeed / 330);
        this.rise = 0;
        this.riseSpeed = 0;
      }
    }
  }

  /**
   * How far [eye]'s pupil goes from where it rests: towards the finger [at], or, with none to look
   * at, [ahead] of the eye's centre while the mood holds, for one whose pupils rest looking up.
   */
  private look(eye: Eye, at: Point | null, ahead: number): Point {
    if (!at) {
      return this.mood === "still" || !this.player.looksUp
        ? zero
        : { x: ahead - eye.rest.x, y: -eye.rest.y };
    }
    const to = { x: at.x - eye.centre.x, y: at.y - eye.centre.y };
    const far = Math.hypot(to.x, to.y);
    if (far === 0) return { x: -eye.rest.x, y: -eye.rest.y };
    const reach = Math.min(this.mood === "surprised" ? 50 : 36, far * 0.25);
    return { x: (to.x / far) * reach - eye.rest.x, y: (to.y / far) * reach - eye.rest.y };
  }

  /** How it is drawn now. A hop presses the body together a little in the air. */
  get pose(): MascotPlayPose {
    const squash = clamp(this.squash + Math.min(0.09, -this.rise / 2600), -0.34, 0.34);
    return {
      mood: this.mood,
      width: 1 + squash * 0.75,
      height: 1 - squash,
      lean: this.lean,
      rise: this.rise,
      left: this.left,
      right: this.right,
      face: this.face,
    };
  }
}
