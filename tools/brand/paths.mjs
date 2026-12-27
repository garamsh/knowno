// SVG path data as the brand's drawings write it, read into parts, moved, and written for each client.

/** The numbers each command takes. */
const sizes = { M: 2, L: 2, H: 1, V: 1, C: 6, Q: 4, A: 7 };

/**
 * The parts of absolute path data, as { command, numbers }, H and V written as L.
 * An arc is a circle's: `A r r 0 large sweep x y`.
 */
export function segments(d, where) {
  const out = [];
  let [x, y] = [0, 0];
  if (/[^MLHVCQAZ\d\s.,-]/.test(d)) {
    throw new Error(`${where}: path data other than absolute M, L, H, V, C, Q, A and Z: ${d}`);
  }
  for (const [, command, rest] of d.matchAll(/([MLHVCQAZ])([^MLHVCQAZ]*)/g)) {
    const numbers = (rest.match(/-?(?:\d+\.?\d*|\.\d+)/g) ?? []).map(Number);
    if (command === "Z") {
      out.push({ command, numbers: [] });
      continue;
    }
    const size = sizes[command];
    if (numbers.length === 0 || numbers.length % size !== 0) throw new Error(`${where}: ${command}${rest} is cut short`);
    for (let i = 0; i < numbers.length; i += size) {
      let part = numbers.slice(i, i + size);
      if (command === "H") part = [part[0], y];
      if (command === "V") part = [x, part[0]];
      if (command === "A" && part[0] !== part[1]) throw new Error(`${where}: an arc that is no circle's: ${d}`);
      [x, y] = part.slice(-2);
      out.push({ command: command === "M" && i === 0 ? "M" : "HVM".includes(command) ? "L" : command, numbers: part });
    }
  }
  return out;
}

const hundredth = (n) => Math.round(n * 100) / 100;

/** [parts] turned, moved and scaled as an SVG [transform] of rotate(a x y), translate(x y) and scale(x y) says, to a hundredth. */
export function moved(parts, transform = "", where) {
  const moves = [...transform.matchAll(/(\w+)\(([^)]*)\)/g)].map(([, name, list]) => {
    const [a, b, c] = list.trim().split(/[\s,]+/).map(Number);
    if (name === "translate") return ([x, y]) => [x + a, y + (b ?? 0)];
    if (name === "scale") {
      if (parts.some(({ command }) => command === "A")) throw new Error(`${where}: an arc is not scaled`);
      return ([x, y]) => [x * a, y * (b ?? a)];
    }
    if (name !== "rotate") throw new Error(`${where}: ${name} is no turn, move or scale`);
    const [sin, cos] = [Math.sin((a * Math.PI) / 180), Math.cos((a * Math.PI) / 180)];
    const [cx, cy] = [b ?? 0, c ?? 0];
    return ([x, y]) => [cx + (x - cx) * cos - (y - cy) * sin, cy + (x - cx) * sin + (y - cy) * cos];
  });
  // The last of the list applies first.
  const move = (point) => moves.reduceRight((at, each) => each(at), point).map(hundredth);
  return parts.map(({ command, numbers }) => {
    // A circle's arc turns and moves with its end alone.
    const kept = command === "A" ? [hundredth(numbers[0]), hundredth(numbers[1]), ...numbers.slice(2, 5)] : [];
    const points = numbers.slice(kept.length);
    return {
      command,
      numbers: [
        ...kept,
        ...Array.from({ length: points.length / 2 }, (_, i) => move([points[2 * i], points[2 * i + 1]])).flat(),
      ],
    };
  });
}

/** [parts] as SVG path data. */
export const pathData = (parts) => parts.map(({ command, numbers }) => command + numbers.join(" ")).join("");

/** [parts] as a Dart expression of a Path. */
export const dartPath = (parts) => {
  const call = { M: "moveTo", L: "lineTo", C: "cubicTo", Q: "quadraticBezierTo", Z: "close" };
  return `Path()${parts
    .map(({ command, numbers: n }) =>
      command === "A"
        ? `..arcToPoint(const Offset(${n[5]}, ${n[6]}), radius: const Radius.circular(${n[0]}), largeArc: ${n[3] === 1}, clockwise: ${n[4] === 1})`
        : `..${call[command]}(${n.join(", ")})`,
    )
    .join("")}`;
};

/** [name] as the app's enum value: comb-pot as combPot. */
export const camel = (name) => name.replace(/-(\w)/g, (_, letter) => letter.toUpperCase());
