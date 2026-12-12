import { agentCloseModes, allowedCloseModes } from '../closeModes';

describe('closeModes', () => {
  it('gives agents the usual close and the farewell by default', () => {
    expect(agentCloseModes({})).toEqual(['default', 'farewell']);
    expect(agentCloseModes({ agent_close_modes: [] })).toEqual([
      'default',
      'farewell',
    ]);
  });

  it('follows the modes the account allows agents, in the dialog order', () => {
    expect(
      agentCloseModes({ agent_close_modes: ['direct', 'default'] })
    ).toEqual(['default', 'direct']);
  });

  it('keeps every mode for administrators', () => {
    expect(
      allowedCloseModes({ agent_close_modes: ['farewell'] }, true)
    ).toEqual(['default', 'farewell', 'direct']);
    expect(
      allowedCloseModes({ agent_close_modes: ['farewell'] }, false)
    ).toEqual(['farewell']);
  });
});
