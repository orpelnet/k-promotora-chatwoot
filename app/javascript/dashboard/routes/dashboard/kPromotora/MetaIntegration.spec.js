import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import MetaIntegration from './MetaIntegration.vue';
import api from 'dashboard/api/kPromotora';
const route = reactive({ params: { accountId: '1' } });
const access = reactive({ configure: true });
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canChangeNative: () => access.configure }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { searchWorkspace: vi.fn(), prepareWorkspace: vi.fn() },
}));
const global = {
  stubs: {
    Button: {
      props: ['label', 'disabled', 'type'],
      template:
        '<button :type="type||\'button\'" :disabled="disabled">{{label}}</button>',
    },
    HubCommandSubmission: {
      props: ['command'],
      template: '<div data-test="confirmation" />',
    },
  },
};
const connection = () => ({
  enabled: true,
  project: '11111111-1111-4111-8111-111111111111',
  writes: false,
  connection: {
    revision: 2,
    account: '123',
    page: '456',
    instagram: '789',
    destination: '5511999999999',
    category: 'FINANCIAL_PRODUCTS_SERVICES',
    api_version: 'v25.0',
    budget_cap: '100.00',
    verified: true,
    tokenConfigured: true,
  },
});
beforeEach(() => {
  vi.resetAllMocks();
  route.params.accountId = '1';
  access.configure = true;
  api.searchWorkspace.mockResolvedValue({ data: { meta: connection() } });
  api.prepareWorkspace.mockResolvedValue({
    data: { command: { id: 'synthetic', payload: { draftId: 'synthetic' } } },
  });
});
it('stages a replacement token for confirmation and clears the secret from the form', async () => {
  const w = mount(MetaIntegration, { global });
  await flushPromises();
  expect(w.find('input[name="meta-token"]').element.value).toBe('');
  await w
    .find('input[name="meta-token"]')
    .setValue('synthetic-replacement-token');
  await w.find('form').trigger('submit');
  await flushPromises();
  expect(api.prepareWorkspace).toHaveBeenCalledWith(
    '1',
    expect.objectContaining({
      action: 'marketing.meta.configure',
      input: expect.objectContaining({
        version: 2,
        token: 'synthetic-replacement-token',
        account: '123',
      }),
    })
  );
  expect(w.find('input[name="meta-token"]').element.value).toBe('');
  expect(w.text()).not.toContain('synthetic-replacement-token');
  expect(w.find('[data-test="confirmation"]').exists()).toBe(true);
  w.unmount();
});
it('ignores late account data and does not carry form values or tokens to another account', async () => {
  const w = mount(MetaIntegration, { global });
  await flushPromises();
  await w.find('input[name="meta-token"]').setValue('synthetic');
  api.searchWorkspace.mockResolvedValueOnce({
    data: {
      meta: {
        enabled: true,
        project: '22222222-2222-4222-8222-222222222222',
        connection: null,
      },
    },
  });
  route.params.accountId = '2';
  await flushPromises();
  expect(w.find('input[name="account"]').element.value).toBe('');
  expect(w.find('input[name="meta-token"]').element.value).toBe('');
  w.unmount();
});
it('keeps read-only users from staging integration configuration', async () => {
  access.configure = false;
  const w = mount(MetaIntegration, { global });
  await flushPromises();
  await w.find('form').trigger('submit');
  await flushPromises();
  expect(api.prepareWorkspace).not.toHaveBeenCalled();
  expect(
    w.find('input[name="meta-token"]').attributes('disabled')
  ).toBeDefined();
  w.unmount();
});
it('does not apply a late staged response or clear the token of the next account', async () => {
  let finish;
  api.prepareWorkspace.mockReturnValueOnce(
    new Promise(resolve => {
      finish = resolve;
    })
  );
  const w = mount(MetaIntegration, { global });
  await flushPromises();
  await w.find('input[name="meta-token"]').setValue('synthetic-first-token');
  await w.find('form').trigger('submit');
  await flushPromises();
  api.searchWorkspace.mockResolvedValueOnce({
    data: {
      meta: {
        enabled: true,
        project: '22222222-2222-4222-8222-222222222222',
        connection: null,
      },
    },
  });
  route.params.accountId = '2';
  await flushPromises();
  await w.find('input[name="meta-token"]').setValue('synthetic-next-token');
  finish({ data: { command: { id: 'stale', payload: { draftId: 'stale' } } } });
  await flushPromises();
  expect(w.find('input[name="meta-token"]').element.value).toBe(
    'synthetic-next-token'
  );
  expect(w.find('[data-test="confirmation"]').exists()).toBe(false);
  w.unmount();
});
