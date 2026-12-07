import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import Overview from './Overview.vue';
import api from 'dashboard/api/kPromotora';

const route = reactive({ params: { accountId: '1' } });
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { overview: vi.fn() },
}));

const render = () =>
  mount(Overview, {
    global: { stubs: { Button: true, Spinner: true } },
  });

describe('K Promotora overview', () => {
  beforeEach(() => {
    route.params.accountId = '1';
  });

  it('renders bounded aggregate data without mutation controls', async () => {
    api.overview.mockResolvedValue({
      data: {
        configured: true,
        environment: 'staging',
        production: { created: 5, paid: 2, cancelled: 0 },
        productHealth: [{ product: 'clt', state: 'paid', count: 2 }],
      },
    });
    const wrapper = render();
    await flushPromises();
    expect(api.overview).toHaveBeenCalledWith('1', { days: '7', mode: 'real' });
    expect(wrapper.text()).toContain('CLT');
    expect(wrapper.text()).toContain('K_PROMOTORA.READ_ONLY');
    wrapper.unmount();
  });

  it('clears financial data when authorization has been revoked', async () => {
    api.overview.mockRejectedValue({ response: { status: 403 } });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('[role="alert"]').text()).toBe('K_PROMOTORA.FORBIDDEN');
    expect(wrapper.find('table').exists()).toBe(false);
    wrapper.unmount();
  });

  it('discards an old tenant response after switching accounts', async () => {
    let resolveFirst;
    api.overview.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveFirst = resolve;
        })
    );
    api.overview.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = render();
    route.params.accountId = '2';
    await flushPromises();
    resolveFirst({
      data: {
        configured: true,
        productHealth: [{ product: 'clt', state: 'paid', count: 999 }],
      },
    });
    await flushPromises();
    expect(wrapper.text()).not.toContain('999');
    expect(wrapper.find('[role="alert"]').text()).toBe('K_PROMOTORA.FORBIDDEN');
    wrapper.unmount();
  });
});
