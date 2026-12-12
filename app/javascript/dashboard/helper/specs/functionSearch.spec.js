import { flattenMenuItems, searchFunctions } from '../functionSearch';

const menu = [
  { label: 'Painel', icon: 'i-lucide-chart-column', to: '/painel' },
  {
    label: 'Configurações',
    icon: 'i-lucide-bolt',
    children: [
      { label: 'Agentes', icon: 'i-lucide-square-user', to: '/agentes' },
      { label: 'Mensagens padrão', icon: {}, to: '/mensagens' },
    ],
  },
];

describe('functionSearch', () => {
  const entries = flattenMenuItems(menu);

  it('lists every page with the groups above it', () => {
    expect(entries.map(entry => entry.path.join(' › '))).toEqual([
      'Painel',
      'Configurações › Agentes',
      'Configurações › Mensagens padrão',
    ]);
    expect(entries[2].icon).toBe('i-lucide-bolt');
  });

  it('finds functions ignoring accents and case', () => {
    expect(searchFunctions(entries, 'mensagens PADRAO')[0].to).toBe(
      '/mensagens'
    );
    expect(searchFunctions(entries, 'configuracoes')).toHaveLength(2);
    expect(searchFunctions(entries, '')).toEqual([]);
  });
});
