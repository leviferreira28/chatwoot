import {
  buildSidebarSections,
  containsRoute,
  hasAllowedLink,
} from '../sidebarSections';

const layout = [
  { key: 'MAIN', color: 'bg-n-teal-9', groups: [{ items: ['Home'] }] },
  {
    key: 'ADMIN',
    color: 'bg-n-ruby-9',
    groups: [
      { key: 'TEAM', items: ['Agents'] },
      { key: 'OPERATION', items: ['Labels'] },
    ],
  },
  { key: 'SETUP', color: 'bg-n-slate-9', groups: [{ items: ['Account'] }] },
];

describe('sidebarSections', () => {
  it('places each entry in its group and drops empty groups', () => {
    const sections = buildSidebarSections(
      [{ name: 'Home' }, { name: 'Agents' }, { name: 'Account' }],
      layout
    );
    expect(sections.map(section => section.key)).toEqual([
      'MAIN',
      'ADMIN',
      'SETUP',
    ]);
    expect(sections[1].groups).toEqual([
      { key: 'TEAM', items: [{ name: 'Agents' }] },
    ]);
  });

  it('keeps entries missing from the layout in the last group', () => {
    const sections = buildSidebarSections(
      [{ name: 'Home' }, { name: 'New page' }],
      layout
    );
    expect(sections.at(-1).key).toEqual('SETUP');
    expect(sections.at(-1).groups[0].items).toEqual([{ name: 'New page' }]);
  });

  it('knows whether an entry has a page the agent may open', () => {
    const allowed = to => to === 'ok';
    expect(hasAllowedLink({ to: 'ok' }, allowed)).toBe(true);
    expect(hasAllowedLink({ to: 'no' }, allowed)).toBe(false);
    expect(
      hasAllowedLink(
        { children: [{ children: [{ to: 'no' }, { to: 'ok' }] }] },
        allowed
      )
    ).toBe(true);
  });

  it('finds the entry of the current page', () => {
    const resolvePath = to => to;
    const route = { name: 'agent_list', path: '/app/agents/1' };
    expect(containsRoute({ to: '/app/agents' }, route, resolvePath)).toBe(true);
    expect(
      containsRoute(
        { children: [{ activeOn: ['agent_list'] }] },
        route,
        resolvePath
      )
    ).toBe(true);
    expect(containsRoute({ to: '/app/labels' }, route, resolvePath)).toBe(
      false
    );
  });
});
