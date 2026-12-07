import { flushPromises, mount } from '@vue/test-utils';
import HubCommandSubmission from './HubCommandSubmission.vue';
import HubCatalogEditor from './HubCatalogEditor.vue';
import HubPolicyEditor from './HubPolicyEditor.vue';
import HubConfirmation from './HubConfirmation.vue';

const routing = vi.hoisted(() => ({ query: {}, replace: vi.fn() }));
vi.mock('vue-router', () => ({
  useRoute: () => ({ params: { accountId: '1' }, query: routing.query }),
  useRouter: () => ({ replace: routing.replace }),
}));
import api from 'dashboard/api/kPromotora';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/kPromotora', () => ({
  default: {
    confirmHub: vi.fn(),
    completeHub: vi.fn(),
    hubCommandStatus: vi.fn(),
    hub: vi.fn(),
  },
}));
const Button = { props: ['label'], template: '<button>{{ label }}</button>' };
const command = {
  id: '00000000-0000-4000-8000-000000000001',
  action: 'partner.create',
  target: 'bank-a',
  baseRevision: 0,
  payload: { code: 'bank-a', name: 'Bank A', kind: 'bank' },
  reason: 'Verified catalog',
};
const renderSubmission = () =>
  mount(HubCommandSubmission, {
    props: { accountId: '1', command },
    global: { stubs: { Button } },
  });

describe('native Hub command workflow', () => {
  beforeEach(() => {
    vi.resetAllMocks();
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  it('starts confirmation with only the reviewed command and never collects passwords', async () => {
    api.confirmHub.mockRejectedValue({ response: { status: 403 } });
    const wrapper = renderSubmission();
    await wrapper.find('button').trigger('click');
    await flushPromises();
    expect(api.confirmHub).toHaveBeenCalledWith('1', { command });
    expect(wrapper.find('input').exists()).toBe(false);
    expect(wrapper.find('[role="alert"]').text()).toBe('K_PROMOTORA.FORBIDDEN');
    wrapper.unmount();
  });

  it('does not redirect a late confirmation after the account component has been destroyed', async () => {
    let finish;
    api.confirmHub.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = renderSubmission();
    await wrapper.find('button').trigger('click');
    wrapper.unmount();
    finish({
      data: {
        authorizationUrl: 'https://identity.example.test/authorize',
        commandId: command.id,
      },
    });
    await flushPromises();
    expect(api.completeHub).not.toHaveBeenCalled();
  });

  it('clears callback secrets from the URL and only reports confirmed executor completion', async () => {
    vi.useFakeTimers();
    routing.query = { state: 'one-use-state', code: 'one-use-code' };
    sessionStorage.setItem('kp-hub-command:1', command.id);
    api.completeHub.mockResolvedValue({
      data: { id: command.id, status: 'pending' },
    });
    api.hubCommandStatus.mockResolvedValue({
      data: { id: command.id, status: 'succeeded' },
    });
    const wrapper = mount(HubConfirmation, {
      global: { stubs: { Button, RouterLink: true } },
    });
    await flushPromises();
    expect(api.completeHub).toHaveBeenCalledWith('1', {
      state: 'one-use-state',
      code: 'one-use-code',
    });
    expect(routing.replace.mock.calls[0][0].query).toEqual({
      commandId: command.id,
    });
    expect(wrapper.find('[role="status"]').text()).toBe(
      'K_PROMOTORA.COMMAND.STATUS.pending'
    );
    await vi.advanceTimersByTimeAsync(1500);
    await flushPromises();
    expect(wrapper.find('[role="status"]').text()).toBe(
      'K_PROMOTORA.COMMAND.STATUS.succeeded'
    );
    wrapper.unmount();
  });

  it('reconciles a lost callback response using the original command without restarting authentication', async () => {
    routing.query = { state: 'one-use-state', code: 'one-use-code' };
    sessionStorage.setItem('kp-hub-command:1', command.id);
    api.completeHub.mockRejectedValue(new Error('Lost response'));
    api.hubCommandStatus.mockResolvedValue({
      data: { id: command.id, status: 'succeeded' },
    });
    const wrapper = mount(HubConfirmation, {
      global: { stubs: { Button, RouterLink: true } },
    });
    await flushPromises();
    await wrapper.find('button').trigger('click');
    await flushPromises();
    expect(api.hubCommandStatus).toHaveBeenCalledWith('1', command.id);
    expect(api.completeHub).toHaveBeenCalledTimes(1);
    expect(api.confirmHub).not.toHaveBeenCalled();
    expect(wrapper.find('[role="status"]').text()).toBe(
      'K_PROMOTORA.COMMAND.STATUS.succeeded'
    );
    wrapper.unmount();
  });

  it('shows downstream acceptance separately and returns to the reviewed workspace resource', async () => {
    routing.query = { commandId: command.id };
    sessionStorage.setItem('kp-command-return:1', 'k_promotora_workspace');
    sessionStorage.setItem('kp-command-resource:1', 'proposals');
    api.hubCommandStatus.mockResolvedValue({
      data: { id: command.id, status: 'succeeded', result: { accepted: true } },
    });
    const wrapper = mount(HubConfirmation, {
      global: {
        stubs: {
          Button,
          RouterLink: { name: 'RouterLink', props: ['to'], template: '<a />' },
        },
      },
    });
    await flushPromises();
    expect(wrapper.find('[role="status"]').text()).toBe(
      'K_PROMOTORA.COMMAND.STATUS.accepted'
    );
    expect(wrapper.findComponent({ name: 'RouterLink' }).props('to')).toEqual({
      name: 'k_promotora_workspace',
      params: { accountId: '1', resource: 'proposals' },
    });
    wrapper.unmount();
    sessionStorage.clear();
  });

  it('preserves a protected credential reference when editing account metadata', async () => {
    const wrapper = mount(HubCatalogEditor, {
      props: {
        accountId: '1',
        collection: 'accounts',
        mode: 'update',
        record: {
          code: 'bank-a',
          name: 'Bank A',
          partner: 'presenca',
          adapter: 'presenca_clt_v1',
          revision: 3,
        },
      },
      global: { stubs: { Button, HubCommandSubmission: true } },
    });
    await wrapper.find('input[maxlength="500"]').setValue('Correct name');
    await wrapper.find('form').trigger('submit');
    const draft = wrapper
      .findComponent({ name: 'HubCommandSubmission' })
      .props('command');
    expect(draft.baseRevision).toBe(3);
    expect(draft.payload).not.toHaveProperty('credentialRef');
    expect(api.confirmHub).not.toHaveBeenCalled();
    wrapper.unmount();
  });

  it('preserves observed time and textual values when reviewing an existing eligibility version', async () => {
    const observed = '2026-12-06T13:04:05.123Z';
    api.hub.mockImplementation((_account, kind) =>
      Promise.resolve({
        data:
          kind === 'policy-schema'
            ? {
                fields: { 'person.documentStatus': 'text' },
                operators: { text: ['eq'] },
              }
            : {
                revision: 2,
                rules: [
                  {
                    id: 'document',
                    name: 'Status',
                    field: 'person.documentStatus',
                    operator: 'eq',
                    value: '0007',
                    enabled: true,
                    stage: 'eligibility',
                  },
                ],
                source_reference: 'synthetic:verified',
                observed_at: observed,
                expires_at: '2099-12-07T13:04:05.456Z',
              },
      })
    );
    const wrapper = mount(HubPolicyEditor, {
      props: { accountId: '1', target: 'clt', scope: 'product' },
      global: { stubs: { Button, HubCommandSubmission: true } },
    });
    await flushPromises();
    await wrapper.find('input[maxlength="500"]').setValue('Reviewed source');
    await wrapper.find('form').trigger('submit');
    const draft = wrapper
      .findComponent({ name: 'HubCommandSubmission' })
      .props('command');
    expect(draft.payload.source.observedAt).toBe(observed);
    expect(draft.payload.rules[0].value).toBe('0007');
    expect(draft.baseRevision).toBe(2);
    wrapper.unmount();
  });
});
