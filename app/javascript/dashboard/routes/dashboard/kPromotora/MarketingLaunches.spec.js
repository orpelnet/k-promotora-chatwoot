import { mount } from '@vue/test-utils';
import MarketingLaunches from './MarketingLaunches.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
const global = {
  stubs: {
    Button: {
      props: ['label', 'disabled'],
      template: '<button :disabled="disabled">{{ label }}</button>',
    },
  },
};
it('shows active products and understandable pending work without publishing controls or internal IDs', async () => {
  const wrapper = mount(MarketingLaunches, {
    props: {
      launches: [
        {
          product: 'clt',
          status: 'review',
          campaign_id: 'synthetic-campaign',
          issues: [],
        },
        {
          product: 'fgts',
          status: 'blocked',
          issues: ['MARKETING_PRODUCT_ADAPTER_PENDING'],
        },
        {
          product: 'inss',
          status: 'unknown',
          issues: ['MARKETING_AI_RECONCILIATION_REQUIRED'],
        },
      ],
    },
    global,
  });
  expect(wrapper.text()).toContain('CLT');
  expect(wrapper.text()).toContain('STATES.review');
  expect(wrapper.text()).toContain('ISSUES.PRODUCT');
  expect(wrapper.text()).toContain('ISSUES.RECONCILE');
  expect(wrapper.text()).not.toContain('synthetic-campaign');
  expect(wrapper.findAll('button')).toHaveLength(1);
  await wrapper.find('button').trigger('click');
  expect(wrapper.emitted('open')[0]).toEqual(['synthetic-campaign']);
  await wrapper.setProps({ busy: true });
  expect(wrapper.find('button').attributes('disabled')).toBeDefined();
  wrapper.unmount();
});
it('keeps unknown provider error bodies out of the interface and hides an empty launch list', () => {
  const wrapper = mount(MarketingLaunches, {
    props: {
      launches: [
        {
          product: 'clt',
          status: 'failed',
          issues: ['sensitive-provider-body'],
        },
      ],
    },
    global,
  });
  expect(wrapper.text()).not.toContain('sensitive-provider-body');
  expect(wrapper.text()).toContain('ISSUES.REVIEW');
  wrapper.unmount();
  const empty = mount(MarketingLaunches, { global });
  expect(empty.find('section').exists()).toBe(false);
  empty.unmount();
});
