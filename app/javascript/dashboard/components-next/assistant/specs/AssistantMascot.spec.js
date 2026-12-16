import { mount } from '@vue/test-utils';
import { nextTick } from 'vue';
import AssistantMascot from '../AssistantMascot.vue';
import { assistantProfile } from 'dashboard/composables/useAssistant';
import { mouthPath } from 'dashboard/helper/mascotFace';

describe('AssistantMascot', () => {
  beforeEach(() => {
    assistantProfile.avatarUrl = '';
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  const hasPath = (wrapper, d) =>
    wrapper.findAll('path').some(path => path.attributes('d') === d);

  it('draws K-Zé with a smile, smiles wide on an answer and is surprised by a click', async () => {
    const wrapper = mount(AssistantMascot, { props: { answerCount: 0 } });
    expect(wrapper.find('svg').exists()).toBe(true);
    expect(hasPath(wrapper, mouthPath('smile'))).toBe(true);

    await wrapper.setProps({ answerCount: 1 });
    expect(hasPath(wrapper, mouthPath('big'))).toBe(true);

    vi.advanceTimersByTime(2000);
    await nextTick();
    expect(hasPath(wrapper, mouthPath('smile'))).toBe(true);

    await wrapper.find('button').trigger('click');
    expect(
      wrapper.findAll('ellipse').some(item => item.attributes('ry') === '22')
    ).toBe(true);
  });

  it('looks flat-mouthed while thinking', async () => {
    const wrapper = mount(AssistantMascot, { props: { isThinking: true } });
    await nextTick();
    expect(hasPath(wrapper, mouthPath('flat'))).toBe(true);
  });

  it('shows the picture sent in Settings › IA instead of the drawn face', () => {
    assistantProfile.avatarUrl = '/rails/active_storage/mascote.png';
    const wrapper = mount(AssistantMascot);
    expect(wrapper.find('img').attributes('src')).toBe(
      '/rails/active_storage/mascote.png'
    );
    expect(wrapper.find('svg').exists()).toBe(false);
  });
});
