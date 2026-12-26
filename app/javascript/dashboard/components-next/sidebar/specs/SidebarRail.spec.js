import { mount } from '@vue/test-utils';
import SidebarRail from '../SidebarRail.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const sections = [
  { key: 'SERVICE', icon: 'i-lucide-message-circle' },
  { key: 'MANAGEMENT', icon: 'i-lucide-chart-column' },
];

const mountRail = (props = {}) =>
  mount(SidebarRail, {
    props: {
      sections,
      activeKey: 'SERVICE',
      homeRoute: { name: 'kz_home' },
      ...props,
    },
    global: {
      mocks: { $t: key => key },
      directives: { tooltip: {} },
      stubs: { RouterLink: { template: '<a><slot /></a>' }, Logo: true },
    },
  });

describe('SidebarRail', () => {
  it('opens an area on a click and shows it over the screen on hover', async () => {
    const wrapper = mountRail();
    const [, management] = wrapper.findAll('button');

    await management.trigger('click');
    await management.trigger('mouseenter');

    expect(wrapper.emitted('select')).toEqual([['MANAGEMENT']]);
    expect(wrapper.emitted('peek')).toEqual([['MANAGEMENT']]);
  });

  it('marks the open area and the areas with unread conversations', () => {
    const wrapper = mountRail({ unreadKeys: ['SERVICE'], isPanelOpen: true });
    const [service, management] = wrapper.findAll('button');

    expect(service.attributes('aria-pressed')).toBe('true');
    expect(service.find('.bg-n-teal-9').exists()).toBe(true);
    expect(management.find('.bg-n-teal-9').exists()).toBe(false);
  });
});
