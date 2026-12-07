import { flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import ProposalDetail from './ProposalDetail.vue';
import api from 'dashboard/api/kPromotora';

const access = vi.hoisted(() => ({ read: null, sign: null }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => ref('1'),
}));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({
    canReadConversation: access.read,
    canOpenWorkerSignature: access.sign,
  }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { proposal: vi.fn(), beginSignature: vi.fn(), signature: vi.fn() },
}));

const detail = {
  id: 'operation-a',
  status: 'Criada',
  partner: 'Presença',
  product: 'CLT',
  requestedNet: '1000.00',
  installments: 12,
  installmentAmount: '99.90',
  observedAt: '2026-12-07T12:00:00Z',
  signatureChecksEnabled: true,
};
const render = () =>
  mount(ProposalDetail, {
    props: { conversationId: 5, operationId: 'operation-a' },
    global: {
      stubs: {
        Button: {
          props: ['label', 'disabled'],
          emits: ['click'],
          template:
            '<button :disabled="disabled" @click="$emit(\'click\')">{{ label }}</button>',
        },
      },
    },
  });

beforeEach(() => {
  vi.useFakeTimers();
  vi.clearAllMocks();
  access.read = ref(true);
  access.sign = ref(true);
  api.proposal.mockResolvedValue({ data: detail });
  api.beginSignature.mockResolvedValue({
    data: {
      id: 'ticket',
      expiresAt: new Date(Date.now() + 90000).toISOString(),
    },
  });
});
afterEach(() => {
  vi.useRealTimers();
});

it('loads proposal details without requesting a bank refresh or exposing a signing link', async () => {
  const wrapper = render();
  await flushPromises();
  expect(wrapper.text()).toContain('1000.00');
  expect(wrapper.text()).toContain('99.90');
  expect(api.beginSignature).not.toHaveBeenCalled();
  expect(wrapper.find('a').exists()).toBe(false);
  access.sign.value = false;
  await flushPromises();
  expect(wrapper.find('button').exists()).toBe(false);
  wrapper.unmount();
});

it('waits for tracking confirmation and rechecks when opening the official page with no referrer', async () => {
  api.signature
    .mockResolvedValueOnce({ data: { state: 'pending' } })
    .mockResolvedValueOnce({
      data: {
        state: 'available',
        expiresAt: new Date(Date.now() + 60000).toISOString(),
      },
    });
  const wrapper = render();
  await flushPromises();
  await wrapper.find('button').trigger('click');
  await flushPromises();
  expect(wrapper.text()).toContain('SIGNATURE.pending');
  await vi.advanceTimersByTimeAsync(2000);
  expect(wrapper.text()).toContain('SIGNATURE.available');
  const click = vi
    .spyOn(HTMLAnchorElement.prototype, 'click')
    .mockImplementation(function navigate() {
      expect(this.href).toBe(
        'https://formalizacao.presencabank.com.br/pb/synthetic'
      );
      expect(this.rel).toContain('noreferrer');
    });
  api.signature.mockResolvedValueOnce({
    data: { url: 'https://formalizacao.presencabank.com.br/pb/synthetic' },
  });
  await wrapper.find('button').trigger('click');
  await flushPromises();
  expect(api.signature).toHaveBeenLastCalledWith(
    '1',
    5,
    'operation-a',
    'ticket',
    true
  );
  expect(click).toHaveBeenCalledTimes(1);
  click.mockRestore();
  wrapper.unmount();
});

it('does not navigate after expiry or revocation rejects the open request', async () => {
  api.signature.mockResolvedValueOnce({
    data: {
      state: 'available',
      expiresAt: new Date(Date.now() + 60000).toISOString(),
    },
  });
  const wrapper = render();
  await flushPromises();
  await wrapper.find('button').trigger('click');
  await flushPromises();
  api.signature.mockRejectedValueOnce({ response: { status: 403 } });
  const click = vi.spyOn(HTMLAnchorElement.prototype, 'click');
  await wrapper.find('button').trigger('click');
  await flushPromises();
  expect(wrapper.text()).toContain('SIGNATURE.error');
  expect(click).not.toHaveBeenCalled();
  click.mockRestore();
  wrapper.unmount();
});

it('drops an outstanding response when the conversation changes and stops polling on unmount', async () => {
  let complete;
  api.beginSignature.mockImplementationOnce(
    () =>
      new Promise(resolve => {
        complete = resolve;
      })
  );
  const wrapper = render();
  await flushPromises();
  await wrapper.find('button').trigger('click');
  await wrapper.setProps({ conversationId: 6 });
  await flushPromises();
  complete({
    data: {
      id: 'old-ticket',
      expiresAt: new Date(Date.now() + 90000).toISOString(),
    },
  });
  await flushPromises();
  expect(api.signature).not.toHaveBeenCalled();
  expect(wrapper.text()).toContain('SIGNATURE.idle');
  wrapper.unmount();
  await vi.advanceTimersByTimeAsync(100000);
  expect(api.signature).not.toHaveBeenCalled();
});

it('bounds pending checks and makes expired availability unavailable locally', async () => {
  api.signature.mockResolvedValue({ data: { state: 'pending' } });
  const wrapper = render();
  await flushPromises();
  await wrapper.find('button').trigger('click');
  await flushPromises();
  await vi.advanceTimersByTimeAsync(92000);
  expect(wrapper.text()).toContain('SIGNATURE.expired');
  expect(api.signature.mock.calls.length).toBeLessThanOrEqual(45);
  api.beginSignature.mockResolvedValueOnce({
    data: {
      id: 'next-ticket',
      expiresAt: new Date(Date.now() + 90000).toISOString(),
    },
  });
  api.signature.mockResolvedValueOnce({
    data: {
      state: 'available',
      expiresAt: new Date(Date.now() + 1000).toISOString(),
    },
  });
  await wrapper.find('button').trigger('click');
  await flushPromises();
  expect(wrapper.text()).toContain('SIGNATURE.available');
  await vi.advanceTimersByTimeAsync(1001);
  expect(wrapper.text()).toContain('SIGNATURE.expired');
  wrapper.unmount();
});
