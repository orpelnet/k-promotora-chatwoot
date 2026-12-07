import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import Workspace from './Workspace.vue';
import WorkspaceEditor from './WorkspaceEditor.vue';
import api from 'dashboard/api/kPromotora';

const route = reactive({ params: { accountId: '1', resource: 'leads' } });
const access = reactive({ write: true });
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canChangeNative: () => access.write }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: {
    workspace: vi.fn(),
    searchWorkspace: vi.fn(),
    prepareWorkspace: vi.fn(),
  },
}));
const global = {
  stubs: {
    MarketingNavigation: true,
    Button: {
      props: ['label', 'disabled', 'type'],
      template:
        '<button :type="type || \'button\'" :disabled="disabled">{{ label }}</button>',
    },
    HubCommandSubmission: {
      name: 'HubCommandSubmission',
      props: ['command', 'returnResource'],
      template: '<div data-test="identity-confirmation" />',
    },
  },
};
const detail = () => ({
  id: '7',
  editable: true,
  version: 2,
  baseContentHash: 'a'.repeat(64),
  name: 'Synthetic lead',
  fields: {
    nome: 'Synthetic lead',
    telefone: '11999990000',
    dadosBancarios: { agencia: '0001' },
  },
});
beforeEach(() => {
  vi.resetAllMocks();
  Object.assign(route.params, { accountId: '1', resource: 'leads' });
  access.write = true;
  api.searchWorkspace.mockResolvedValue({
    data: { leads: [{ id: '7', name: 'Synthetic lead' }] },
  });
  api.workspace.mockResolvedValue({ data: detail() });
});
it('prepares corrections and then requires the separate identity-confirmed command', async () => {
  api.prepareWorkspace.mockResolvedValue({
    data: {
      command: {
        id: 'draft',
        action: 'leads.save',
        payload: { draftId: 'draft' },
      },
    },
  });
  const wrapper = mount(Workspace, { global });
  await flushPromises();
  await wrapper
    .findAll('button')
    .find(item => item.text() === 'K_PROMOTORA.WORKSPACE.OPEN')
    .trigger('click');
  await flushPromises();
  expect(
    wrapper.find('input[id="native-dadosBancarios.agencia"]').element.value
  ).toBe('0001');
  expect(wrapper.find('input[id="native-cpf"]').exists()).toBe(false);
  await wrapper
    .find('#native-reason')
    .setValue('Reviewed correction of synthetic data');
  await wrapper.findAll('form')[1].trigger('submit');
  await flushPromises();
  expect(api.prepareWorkspace).toHaveBeenCalledWith(
    '1',
    expect.objectContaining({
      action: 'leads.save',
      target: '7',
      input: expect.objectContaining({
        version: 2,
        fields: expect.objectContaining({
          dadosBancarios: expect.objectContaining({ agencia: '0001' }),
        }),
      }),
    })
  );
  expect(
    wrapper.findComponent({ name: 'HubCommandSubmission' }).props('command')
      .payload
  ).toEqual({ draftId: 'draft' });
  expect(
    wrapper
      .findComponent({ name: 'HubCommandSubmission' })
      .props('returnResource')
  ).toBe('leads');
  wrapper.unmount();
});
it('ignores late results after switching account', async () => {
  let finish;
  api.searchWorkspace.mockReturnValueOnce(
    new Promise(resolve => {
      finish = resolve;
    })
  );
  const wrapper = mount(Workspace, { global });
  await flushPromises();
  route.params.accountId = '2';
  await flushPromises();
  finish({ data: { leads: [{ id: '9', name: 'must-not-leak' }] } });
  await flushPromises();
  expect(wrapper.text()).not.toContain('must-not-leak');
  expect(api.searchWorkspace).toHaveBeenLastCalledWith('2', 'leads', {
    query: '',
  });
  wrapper.unmount();
});
it('keeps readers from editing or submitting corrections', () => {
  access.write = false;
  const wrapper = mount(WorkspaceEditor, {
    props: { resource: 'leads', detail: detail() },
    global,
  });
  expect(
    wrapper.find('input[id="native-nome"]').attributes('disabled')
  ).toBeDefined();
  expect(wrapper.findAll('button')).toHaveLength(0);
  wrapper.unmount();
});
it('requires an identified consent message and explicit attestation before signature review', async () => {
  const wrapper = mount(WorkspaceEditor, {
    props: {
      resource: 'proposals',
      detail: {
        id: 'operation',
        conversation_id: '20',
        origin: 'worker',
        terminal: false,
      },
    },
    global,
  });
  await wrapper
    .find('#native-reason')
    .setValue('Reviewed explicit customer request');
  const button = wrapper
    .findAll('button')
    .find(item => item.text() === 'K_PROMOTORA.WORKSPACE.SEND_SIGNATURE');
  expect(button.attributes('disabled')).toBeDefined();
  await wrapper.find('#native-consent-message').setValue('12');
  await wrapper.find('input[type=checkbox]').setValue(true);
  await button.trigger('click');
  expect(wrapper.emitted('review')[0][0]).toEqual({
    action: 'signature.send',
    target: 'operation',
    input: {
      conversationId: '20',
      consentMessageId: '12',
      consentConfirmed: true,
    },
    reason: 'Reviewed explicit customer request',
  });
  wrapper.unmount();
});
it('does not offer worker activation when processing is not authorized', () => {
  const wrapper = mount(WorkspaceEditor, {
    props: {
      resource: 'operations',
      detail: {
        revision: 0,
        startAllowed: false,
        fresh: true,
        accountMatches: true,
      },
    },
    global,
  });
  expect(
    wrapper
      .find('#native-action')
      .findAll('option')
      .map(item => item.element.value)
  ).toEqual(['stop', 'clean', 'configure']);
  wrapper.unmount();
});
it('allows continuing a bounded search even when the current page has no matches', async () => {
  api.searchWorkspace.mockResolvedValueOnce({
    data: { leads: [], next: '250' },
  });
  const wrapper = mount(Workspace, { global });
  await flushPromises();
  await wrapper
    .findAll('button')
    .find(item => item.text() === 'K_PROMOTORA.HUB.NEXT')
    .trigger('click');
  await flushPromises();
  expect(api.searchWorkspace).toHaveBeenLastCalledWith('1', 'leads', {
    query: '',
    after: '250',
  });
  wrapper.unmount();
});

it('creates a local marketing draft and stages exact decimal strings for separate confirmation', async () => {
  route.params.resource = 'marketing';
  api.searchWorkspace.mockResolvedValue({
    data: { enabled: true, campaigns: [] },
  });
  api.prepareWorkspace.mockResolvedValue({
    data: {
      command: {
        id: 'draft',
        action: 'marketing.save',
        payload: { draftId: 'draft' },
      },
    },
  });
  const wrapper = mount(Workspace, { global });
  await flushPromises();
  await wrapper
    .findAll('button')
    .find(item => item.text() === 'K_PROMOTORA.MARKETING.NEW')
    .trigger('click');
  await wrapper.find('#marketing-name').setValue('Synthetic campaign');
  await wrapper.find('#marketing-daily').setValue('10.01');
  await wrapper.find('#marketing-total').setValue('30.03');
  await wrapper
    .find('#marketing-reason')
    .setValue('Reviewed synthetic campaign draft');
  await wrapper.findAll('form')[1].trigger('submit');
  await flushPromises();
  expect(api.prepareWorkspace).toHaveBeenCalledWith(
    '1',
    expect.objectContaining({
      action: 'marketing.save',
      input: expect.objectContaining({
        version: 0,
        brief: expect.objectContaining({ daily: '10.01', total: '30.03' }),
      }),
    })
  );
  expect(
    wrapper
      .findComponent({ name: 'HubCommandSubmission' })
      .props('returnResource')
  ).toBe('marketing');
  wrapper.unmount();
});
