import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import Captain from './Captain.vue';
import api from 'dashboard/api/kPromotora';
const route = reactive({ params: { accountId: '1' } });
const push = vi.fn();
vi.mock('vue-router', () => ({
  useRoute: () => route,
  useRouter: () => ({ push }),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { searchWorkspace: vi.fn() },
}));
const render = () =>
  mount(Captain, {
    global: {
      stubs: {
        MarketingPage: { template: '<section><slot /></section>' },
        MarketingLaunches: {
          name: 'MarketingLaunches',
          props: ['launches'],
          emits: ['open'],
          template: '<div />',
        },
        Banner: { template: '<aside><slot /></aside>' },
        Button: { props: ['label'], template: '<button>{{label}}</button>' },
        RouterLink: { props: ['to'], template: '<a><slot /></a>' },
      },
    },
  });
it('uses scoped existing launches and opens the campaign without enabling paid effects', async () => {
  api.searchWorkspace.mockResolvedValue({
    data: { launches: [{ product: 'clt', status: 'blocked' }], meta: {} },
  });
  const wrapper = render();
  await flushPromises();
  expect(api.searchWorkspace).toHaveBeenCalledWith('1', 'marketing', {});
  expect(wrapper.text()).toContain('K_PROMOTORA.AGENT.PREPARATION');
  wrapper
    .findComponent({ name: 'MarketingLaunches' })
    .vm.$emit('open', 'synthetic-campaign');
  expect(push).toHaveBeenCalledWith({
    name: 'k_promotora_workspace',
    params: { accountId: '1', resource: 'marketing' },
    query: { campaign: 'synthetic-campaign' },
  });
  wrapper.unmount();
});
