import { mount } from '@vue/test-utils';
import { nextTick } from 'vue';
import AssistantMascot from '../AssistantMascot.vue';
import { mouthPath } from 'dashboard/helper/mascotFace';

describe('AssistantMascot', () => {
  beforeEach(() => {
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
});
