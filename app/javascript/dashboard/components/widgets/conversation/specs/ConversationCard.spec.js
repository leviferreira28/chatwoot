import { shallowMount } from '@vue/test-utils';
import ConversationCard from '../ConversationCard.vue';

const marks = { pinned: [], starred: [] };
const role = { isAdmin: false };
vi.mock('dashboard/composables/useAdmin', async () => {
  const { computed } = await import('vue');
  return { useAdmin: () => ({ isAdmin: computed(() => role.isAdmin) }) };
});
vi.mock('dashboard/composables/useConversationMarks', () => ({
  useConversationMarks: () => ({
    isPinned: id => marks.pinned.includes(id),
    isStarred: id => marks.starred.includes(id),
    toggleStar: vi.fn(),
  }),
}));

const defaultChat = {
  id: 1,
  labels: [],
  messages: [],
  priority: null,
  unread_count: 0,
  timestamp: 1700000000,
  created_at: 1700000000,
};

const mountComponent = (chat, currentContact = {}, props = {}) =>
  shallowMount(ConversationCard, {
    props: {
      chat: { ...defaultChat, ...chat },
      currentContact: {
        name: 'Jane Doe',
        thumbnail: '',
        availability_status: 'offline',
        ...currentContact,
      },
      inbox: { id: 1 },
      ...props,
    },
    global: {
      stubs: {
        'fluent-icon': true,
      },
    },
  });

describe('ConversationCard', () => {
  it('does not reserve the labels row when only a persisted SLA policy id is present', () => {
    const wrapper = mountComponent({ sla_policy_id: 1, applied_sla: null });

    expect(wrapper.findComponent({ name: 'CardLabels' }).exists()).toBe(false);
  });

  it('shows the labels row when an active applied SLA is present', () => {
    const wrapper = mountComponent({
      sla_policy_id: 1,
      applied_sla: { id: 1 },
    });

    expect(wrapper.findComponent({ name: 'CardLabels' }).exists()).toBe(true);
  });

  it('does not reserve the labels row when the contact is blocked', () => {
    const wrapper = mountComponent(
      {
        sla_policy_id: 1,
        applied_sla: { id: 1 },
      },
      { blocked: true }
    );

    expect(wrapper.findComponent({ name: 'CardLabels' }).exists()).toBe(false);
  });

  it('uses the bot icon for a Captain assignee', () => {
    const wrapper = mountComponent(
      { meta: { assignee_type: 'Captain::Assistant' } },
      {},
      { showAssignee: true, assignee: { name: 'Captain' } }
    );

    expect(wrapper.findComponent({ name: 'Icon' }).props('icon')).toBe(
      'i-lucide-bot'
    );
  });

  it('shows the pin and a filled star for a pinned favorite', () => {
    marks.pinned = [1];
    marks.starred = [1];
    const wrapper = mountComponent({});
    const icons = wrapper
      .findAllComponents({ name: 'Icon' })
      .map(icon => icon.props('icon'));

    expect(icons).toContain('i-ri-pushpin-2-fill');
    expect(icons).toContain('i-ri-star-fill');
    marks.pinned = [];
    marks.starred = [];
  });

  it('shows the close button to administrators and emits it', async () => {
    role.isAdmin = true;
    const wrapper = mountComponent({ status: 'open' }, {}, { canClose: true });
    const closeIcon = wrapper
      .findAllComponents({ name: 'Icon' })
      .find(icon => icon.props('icon') === 'i-lucide-circle-x');

    await closeIcon.element.parentElement.click();

    expect(wrapper.emitted('closeConversation')).toHaveLength(1);
    role.isAdmin = false;
  });

  it('hides the close button from agents', () => {
    const wrapper = mountComponent({ status: 'open' }, {}, { canClose: true });
    const icons = wrapper
      .findAllComponents({ name: 'Icon' })
      .map(icon => icon.props('icon'));

    expect(icons).not.toContain('i-lucide-circle-x');
  });
});
