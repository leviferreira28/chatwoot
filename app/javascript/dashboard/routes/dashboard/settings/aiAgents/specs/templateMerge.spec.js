import { composeHandoff, composeText, countStatuses } from '../templateMerge';

describe('templateMerge', () => {
  const entries = [
    {
      status: 'same',
      mine: 'Intro\n\n',
      theirs: 'Intro\n\n',
      choice: 'theirs',
    },
    {
      status: 'auto',
      mine: '## 1\nvelho\n',
      theirs: '## 1\nnovo\n\n',
      choice: 'theirs',
    },
    {
      status: 'conflict',
      mine: '## 2\nmeu\n',
      theirs: '## 2\nmodelo\n',
      choice: 'mine',
    },
    { status: 'mine', mine: '## 3\nsó meu\n', theirs: '', choice: 'mine' },
    { status: 'auto', mine: '## 4\nsaiu\n', theirs: '', choice: 'theirs' },
  ];

  it('joins the chosen sections and leaves out the empty ones', () => {
    expect(composeText(entries)).toBe(
      'Intro\n\n## 1\nnovo\n\n## 2\nmeu\n\n## 3\nsó meu\n'
    );
    expect(composeText([])).toBe('');
  });

  it('takes the chosen handoff and counts the statuses', () => {
    expect(
      composeHandoff([{ mine: ' a ', theirs: 'b', choice: 'theirs' }])
    ).toBe('b');
    expect(countStatuses({ prompt: entries, internal_base: [] })).toEqual({
      auto: 2,
      mine: 1,
      conflict: 1,
      same: 1,
    });
  });
});
