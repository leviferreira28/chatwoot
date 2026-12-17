// K-Zé's face, drawn over its blank screen (assets/images/kz-mascot-base.webp, 869×1295 in
// these coordinates). Each expression says how the eyes, brows and mouth look.
// Framings: whole body (login), head and chest, only the head (assistant chat)
export const MASCOT_FRAMES = Object.freeze({
  full: { x: 0, y: 0, width: 869, height: 1295 },
  bust: { x: 40, y: 0, width: 790, height: 760 },
  head: { x: 70, y: 0, width: 740, height: 550 },
});
export const frameViewBox = frame => {
  const { x, y, width, height } = MASCOT_FRAMES[frame];
  return `${x} ${y} ${width} ${height}`;
};
export const MASCOT_SIZE = { width: 869, height: 1295 };
export const FACE_COLOR = '#25d8ff';

export const LEFT_EYE = { x: 298, y: 407 };
export const RIGHT_EYE = { x: 476, y: 407 };
export const MOUTH = { x: 394, y: 475 };

export const EXPRESSIONS = Object.freeze({
  normal: { left: 'open', right: 'open', mouth: 'smile', brow: 'normal' },
  blink: { left: 'closed', right: 'closed', mouth: 'smile', brow: 'normal' },
  happy: { left: 'happy', right: 'happy', mouth: 'big', brow: 'up' },
  thinking: { left: 'open', right: 'open', mouth: 'flat', brow: 'up' },
  wink: { left: 'open', right: 'closed', mouth: 'big', brow: 'normal' },
  surprised: { left: 'wide', right: 'wide', mouth: 'o', brow: 'up' },
});

const BROW_LIFT = { normal: 0, up: -14 };

// Path of a closed eye (a smile-shaped line) or a happy one (an arch)
export const eyeLinePath = (eye, kind) => {
  const bend = kind === 'happy' ? -42 : 18;
  const base = kind === 'happy' ? 12 : 4;
  return `M${eye.x - 38} ${eye.y + base} Q${eye.x} ${eye.y + base + bend} ${eye.x + 38} ${eye.y + base}`;
};

export const browPath = (eye, kind) => {
  const lift = BROW_LIFT[kind] ?? 0;
  return `M${eye.x - 34} ${eye.y - 70 + lift} Q${eye.x} ${eye.y - 88 + lift} ${eye.x + 34} ${eye.y - 70 + lift}`;
};

export const mouthPath = kind => {
  const { x, y } = MOUTH;
  if (kind === 'flat') return `M${x - 30} ${y + 8} L${x + 30} ${y + 8}`;
  if (kind === 'big')
    return `M${x - 60} ${y - 6} Q${x} ${y + 58} ${x + 60} ${y - 6} Z`;
  return `M${x - 55} ${y} Q${x} ${y + 38} ${x + 55} ${y}`;
};
