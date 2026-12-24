import { HINTS, faceHint } from '../faceGuide';

const area = { x: 100, y: 100, width: 400, height: 600 };
const face = (width, centerX = 300, centerY = 400) => ({
  originX: centerX - width / 2,
  originY: centerY - width / 2,
  width,
  height: width,
});

describe('faceHint', () => {
  it('asks for one face in the oval', () => {
    expect(faceHint([], area)).toBe(HINTS.NO_FACE);
    expect(faceHint([face(250), face(250)], area)).toBe(HINTS.ONE_FACE);
  });

  it('asks to come closer or move back until the face fills the oval', () => {
    expect(faceHint([face(120)], area)).toBe(HINTS.CLOSER);
    expect(faceHint([face(390)], area)).toBe(HINTS.FARTHER);
  });

  it('asks to centre the face, then to hold still', () => {
    expect(faceHint([face(250, 420)], area)).toBe(HINTS.CENTER);
    expect(faceHint([face(250, 300, 520)], area)).toBe(HINTS.CENTER);
    expect(faceHint([face(250, 320, 420)], area)).toBe(HINTS.HOLD);
  });
});
