import { mount } from '@vue/test-utils';
import { reactive } from 'vue';
import SidebarSection from '../SidebarSection.vue';

const route = reactive({ name: 'inbox_view', path: '/app/accounts/1/inbox' });
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('../provider', async () => {
  const { ref } = await import('vue');
  return {
    useSidebarContext: () => ({
      isAllowed: () => true,
      isCollapsed: ref(false),
      resolvePath: to => to,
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

const mountSection = isOpen =>
  mount(SidebarSection, {
    props: { sectionKey: 'SERVICE', color: 'bg-n-blue-9', groups, isOpen },
    global: {
      mocks: { $t: key => key },
      stubs: { SidebarGroup: { template: '<li class="entry" />' } },
    },
  });

describe('SidebarSection', () => {
  it('closes on a click even with its page open', async () => {
    const wrapper = mountSection(false);
    expect(wrapper.find('ul').isVisible()).toBe(true);

    await wrapper.find('button').trigger('click');

    expect(wrapper.find('ul').attributes('style')).toContain('display: none');
    expect(wrapper.emitted('toggle')).toBeUndefined();
  });

  it('asks to save the choice when the agent opened the group', async () => {
    const wrapper = mountSection(true);

    await wrapper.find('button').trigger('click');

    expect(wrapper.emitted('toggle')).toHaveLength(1);
  });
});
