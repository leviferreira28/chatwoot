import { mount } from '@vue/test-utils';
import SidebarSection from '../SidebarSection.vue';

vi.mock('../provider', async () => {
  const { ref } = await import('vue');
  return {
    useSidebarContext: () => ({
      isAllowed: () => true,
      isCollapsed: ref(false),
    }),
  };
});

const groups = [
  {
    key: null,
    items: [
      { name: 'Inbox', label: 'Notificações', to: '/app/accounts/1/inbox' },
    ],
  },
];

const mountSection = (isOpen, flat = false) =>
  mount(SidebarSection, {
    props: {
      sectionKey: 'SERVICE',
      color: 'bg-n-blue-9',
      groups,
      isOpen,
      flat,
    },
    global: {
      mocks: { $t: key => key },
      stubs: { SidebarGroup: { template: '<li class="entry" />' } },
    },
  });

describe('SidebarSection', () => {
  it('shows its entries only while it is the open group', () => {
    expect(mountSection(true).find('ul').isVisible()).toBe(true);
    expect(mountSection(false).find('ul').attributes('style')).toContain(
      'display: none'
    );
  });

  it('asks the sidebar to open or close it on a click', async () => {
    const wrapper = mountSection(false);

    await wrapper.find('button').trigger('click');

    expect(wrapper.emitted('toggle')).toHaveLength(1);
  });

  it('shows its entries without the folding title in the rail panel', () => {
    const wrapper = mountSection(false, true);

    expect(wrapper.find('button').exists()).toBe(false);
    expect(wrapper.find('ul').attributes('style')).toBeUndefined();
  });
});
