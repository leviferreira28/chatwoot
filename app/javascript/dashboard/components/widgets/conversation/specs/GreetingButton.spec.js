import { shallowMount } from '@vue/test-utils';
import GreetingButton from '../GreetingButton.vue';

const state = {
  account: { settings: { greeting_message: '{saudacao}, {nome_cliente}!' } },
  user: { id: 5, name: 'Levi Ferreira' },
};
vi.mock('dashboard/composables/store', async () => {
  const { computed } = await import('vue');
  return { useMapGetter: () => computed(() => state.user) };
});
vi.mock('dashboard/composables/useAccount', async () => {
  const { computed } = await import('vue');
  return {
    useAccount: () => ({ currentAccount: computed(() => state.account) }),
  };
});

const chat = (overrides = {}) => ({
  status: 'open',
  messages: [],
  meta: { assignee: { id: 5 }, sender: { name: 'Maria Souza' } },
  ...overrides,
});

const mountButton = props =>
  shallowMount(GreetingButton, {
    props: { chat: chat(), ...props },
    global: { mocks: { $t: key => key }, directives: { tooltip: {} } },
  });

describe('GreetingButton', () => {
  it('offers the greeting to the agent who took the conversation and sends it', async () => {
    const wrapper = mountButton();

    await wrapper.findAll('button')[0].trigger('click');

    expect(wrapper.emitted('send')[0][0]).toMatch(/, Maria!$/);
  });

  it('puts the greeting in the editor with the pencil', async () => {
    const wrapper = mountButton();

    await wrapper.findAll('button')[1].trigger('click');

    expect(wrapper.emitted('edit')).toHaveLength(1);
  });

  it('is hidden once the agent wrote to the customer', () => {
    const wrapper = mountButton({
      chat: chat({ messages: [{ message_type: 1, sender: { id: 5 } }] }),
    });

    expect(wrapper.find('button').exists()).toBe(false);
  });

  it('is hidden for someone else’s conversation and in private notes', () => {
    expect(
      mountButton({ chat: chat({ meta: { assignee: { id: 9 } } }) })
        .find('button')
        .exists()
    ).toBe(false);
    expect(mountButton({ isPrivate: true }).find('button').exists()).toBe(
      false
    );
  });
});
