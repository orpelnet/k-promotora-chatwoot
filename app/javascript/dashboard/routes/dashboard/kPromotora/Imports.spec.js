import { flushPromises, mount } from '@vue/test-utils';
import { reactive, ref } from 'vue';
import Imports from './Imports.vue';
import api from 'dashboard/api/kPromotora';

const route = reactive({ params: { accountId: '1' } });
const uploadAllowed = ref(true);
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({
    canUploadImports: uploadAllowed,
    canConfirmImports: true,
    canSetImportPolicy: true,
  }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { imports: vi.fn(), importBatch: vi.fn(), previewImport: vi.fn() },
}));
const state = () => ({
  enabled: true,
  sourceKey: 'synthetic',
  registeredLeads: 0,
  queue: [],
  batches: [],
  policy: {
    version: 0,
    maxAgeHours: 168,
    dailyLeadLimit: 1000,
    allowUnknownConsent: false,
  },
});
const batch = () => ({
  id: '11111111-1111-4111-8111-111111111111',
  status: 'preview',
  comparison: { new: 1 },
  summary: { dataPending: 0, excludedWithoutPhone: 0, issues: [] },
  baseBatchId: null,
  reviewDigest: 'a'.repeat(64),
});
const render = () =>
  mount(Imports, {
    global: {
      stubs: {
        Button: {
          props: ['label', 'disabled', 'type'],
          template:
            '<button :type="type || \'button\'" :disabled="disabled">{{ label }}</button>',
        },
        HubCommandSubmission: {
          name: 'HubCommandSubmission',
          props: ['command', 'returnRoute'],
          template: '<div data-test="review" />',
        },
      },
    },
  });

beforeEach(() => {
  vi.resetAllMocks();
  route.params.accountId = '1';
  uploadAllowed.value = true;
  api.imports.mockResolvedValue({ data: state() });
});

it('uploads the exact File and requires a separate reviewed command to confirm', async () => {
  api.previewImport.mockResolvedValue({ data: batch() });
  const wrapper = render();
  await flushPromises();
  const file = new File(['synthetic CSV'], 'synthetic.csv', {
    type: 'text/csv',
  });
  Object.defineProperty(wrapper.find('input[type=file]').element, 'files', {
    value: [file],
  });
  await wrapper.find('input[type=file]').trigger('change');
  await wrapper.find('form').trigger('submit');
  await flushPromises();
  expect(api.previewImport).toHaveBeenCalledWith('1', file);
  expect(wrapper.find('[data-test=review]').exists()).toBe(false);
  await wrapper
    .find('input[type=text]')
    .setValue('Reviewed synthetic snapshot');
  await wrapper.findAll('form')[1].trigger('submit');
  await flushPromises();
  const review = wrapper.findComponent({ name: 'HubCommandSubmission' });
  expect(review.props('command')).toMatchObject({
    action: 'imports.confirm',
    target: batch().id,
    payload: { baseBatchId: null, reviewDigest: batch().reviewDigest },
  });
  expect(review.props('returnRoute')).toBe('k_promotora_imports');
  wrapper.unmount();
});

it('hides upload from readers and discards late responses from another account', async () => {
  uploadAllowed.value = false;
  let finish;
  api.imports.mockReturnValueOnce(
    new Promise(resolve => {
      finish = resolve;
    })
  );
  const wrapper = render();
  await flushPromises();
  route.params.accountId = '2';
  await flushPromises();
  finish({ data: { ...state(), sourceKey: 'must-not-leak' } });
  await flushPromises();
  expect(wrapper.find('input[type=file]').exists()).toBe(false);
  expect(
    wrapper.findComponent({ name: 'ImportPolicy' }).props('sourceKey')
  ).toBe('synthetic');
  wrapper.unmount();
});

it('shows upload failure without presenting a confirmed batch', async () => {
  api.previewImport.mockRejectedValue({ response: { status: 409 } });
  const wrapper = render();
  await flushPromises();
  Object.defineProperty(wrapper.find('input[type=file]').element, 'files', {
    value: [new File(['synthetic'], 'test.csv')],
  });
  await wrapper.find('input[type=file]').trigger('change');
  await wrapper.find('form').trigger('submit');
  await flushPromises();
  expect(wrapper.find('[role=alert]').text()).toBe(
    'K_PROMOTORA.IMPORTS.INVALID'
  );
  expect(wrapper.findComponent({ name: 'ImportBatch' }).exists()).toBe(false);
  wrapper.unmount();
});
