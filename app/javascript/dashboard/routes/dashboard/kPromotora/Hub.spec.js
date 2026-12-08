import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import Hub from './Hub.vue';
import api from 'dashboard/api/kPromotora';

const route = reactive({ params: { accountId: '1' }, query: {} });
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({
    canConfigureHub: false,
    canPublishHub: false,
    canUseNative: () => false,
  }),
}));
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/kPromotora', () => ({ default: { hub: vi.fn() } }));
const render = () =>
  mount(Hub, {
    global: {
      stubs: {
        Button: { props: ['label'], template: '<button>{{ label }}</button>' },
        Spinner: true,
      },
    },
  });

describe('K Promotora Hub', () => {
  beforeEach(() => {
    vi.resetAllMocks();
    route.params.accountId = '1';
    route.query = {};
  });

  it('opens the existing eligibility screen from its direct link', async () => {
    route.query = { view: 'eligibility' };
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('select').element.value).toBe('eligibility');
    expect(api.hub).not.toHaveBeenCalled();
    wrapper.unmount();
  });

  it('renders scoped catalog data and fetches the next page without mutation controls', async () => {
    api.hub.mockResolvedValueOnce({
      data: {
        records: [{ code: 'bank-a', name: 'Bank A', active: false }],
        next: 'bank-a',
        environment: 'staging',
      },
    });
    api.hub.mockResolvedValueOnce({
      data: { records: [], next: null, environment: 'staging' },
    });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).toContain('Bank A');
    expect(wrapper.text()).toContain('K_PROMOTORA.HUB.DISABLED');
    expect(api.hub).toHaveBeenCalledWith('1', 'partners', { limit: 50 });
    await wrapper.findAll('button').at(-1).trigger('click');
    await flushPromises();
    expect(api.hub).toHaveBeenLastCalledWith('1', 'partners', {
      limit: 50,
      after: 'bank-a',
    });
    expect(wrapper.text()).not.toContain('Bank A');
    wrapper.unmount();
  });

  it('shows stale engine executions and preserves attempt order without calling financial providers', async () => {
    api.hub.mockResolvedValue({
      data: { records: [], environment: 'staging', next: null },
    });
    const wrapper = render();
    await flushPromises();
    api.hub.mockResolvedValue({
      data: {
        records: [
          {
            id: 'request',
            product: 'clt',
            state: 'creation_pending',
            stale: true,
            attempts: [
              {
                binding: 'a',
                ordinal: 1,
                partner: 'Bank A',
                state: 'no_offer',
              },
              {
                binding: 'b',
                ordinal: 2,
                partner: 'Bank B',
                state: 'submitting',
              },
            ],
          },
        ],
        next: null,
        environment: 'staging',
      },
    });
    await wrapper.find('select').setValue('motor');
    await flushPromises();
    expect(api.hub).toHaveBeenLastCalledWith('1', 'motor', { limit: 50 });
    expect(wrapper.text()).toContain('K_PROMOTORA.HUB.STALE');
    expect(
      wrapper
        .find('table')
        .findAll('li')
        .map(row => row.text())
    ).toEqual([
      '1. Bank A · K_PROMOTORA.HUB.STATES.no_offer',
      '2. Bank B · K_PROMOTORA.HUB.STATES.submitting',
    ]);
    wrapper.unmount();
  });

  it('discards the previous account response and removes data when access is revoked', async () => {
    let resolveFirst;
    api.hub.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveFirst = resolve;
        })
    );
    api.hub.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = render();
    route.params.accountId = '2';
    await flushPromises();
    resolveFirst({ data: { records: [{ code: 'old', name: 'Old account' }] } });
    await flushPromises();
    expect(wrapper.text()).not.toContain('Old account');
    expect(wrapper.find('[role="alert"]').text()).toBe('K_PROMOTORA.FORBIDDEN');
    expect(wrapper.find('table').exists()).toBe(false);
    wrapper.unmount();
  });
});
