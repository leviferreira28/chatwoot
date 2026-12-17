import {
  activeAnnouncement,
  arrangeHomeBlocks,
  moveHomeBlock,
  visibleHomeBlocks,
} from '../homeLayout';

describe('homeLayout', () => {
  it('keeps the saved order and appends blocks the layout does not list', () => {
    const blocks = arrangeHomeBlocks({
      blocks: [
        { key: 'now', visible: true },
        { key: 'greeting', visible: false },
        { key: 'unknown', visible: true },
      ],
    });
    expect(blocks.slice(0, 3)).toEqual([
      { key: 'now', visible: true },
      { key: 'greeting', visible: false },
      { key: 'announcement', visible: true },
    ]);
    expect(blocks).toHaveLength(7);
  });

  it('lists only the visible blocks', () => {
    expect(
      visibleHomeBlocks({ blocks: [{ key: 'greeting', visible: false }] })
    ).not.toContain('greeting');
  });

  it('shows the announcement only when on and filled', () => {
    expect(
      activeAnnouncement({ announcement: { enabled: false, title: 'x' } })
    ).toBeNull();
    expect(activeAnnouncement({ announcement: { enabled: true } })).toBeNull();
    expect(
      activeAnnouncement({ announcement: { enabled: true, title: 'Aviso' } })
    ).toEqual({ enabled: true, title: 'Aviso' });
  });

  it('moves a block up or down within the list', () => {
    const blocks = [{ key: 'a' }, { key: 'b' }, { key: 'c' }];
    expect(moveHomeBlock(blocks, 1, -1).map(block => block.key)).toEqual([
      'b',
      'a',
      'c',
    ]);
    expect(moveHomeBlock(blocks, 2, 1)).toBe(blocks);
  });
});
