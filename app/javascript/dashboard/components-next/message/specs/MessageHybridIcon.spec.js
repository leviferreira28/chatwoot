import { mount } from '@vue/test-utils';
import { ref } from 'vue';
import MessageHybridIcon from '../MessageHybridIcon.vue';

const contentAttributes = ref({});
vi.mock('../provider.js', () => ({
  useMessageContext: () => ({ contentAttributes }),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const mountIcon = attributes => {
  contentAttributes.value = attributes;
  return mount(MessageHybridIcon, {
    global: { directives: { tooltip: {} }, stubs: { Icon: true } },
  });
};

describe('MessageHybridIcon', () => {
  it('marks a message sent by the linked connection', () => {
    const wrapper = mountIcon({ hybridState: 'sent' });
    expect(wrapper.attributes('aria-label')).toBe('HYBRID_TAG.TOOLTIP');
  });

  it('marks a message the official API sent, with its own explanation', () => {
    expect(
      mountIcon({ hybridState: 'official_fallback' }).attributes('aria-label')
    ).toBe('HYBRID_TAG.FALLBACK_TOOLTIP');
    expect(
      mountIcon({ hybridState: 'official_resent' }).attributes('aria-label')
    ).toBe('HYBRID_TAG.RESENT_TOOLTIP');
  });

  it('shows nothing outside hybrid mode', () => {
    expect(mountIcon({}).html()).toBe('<!--v-if-->');
  });
});
