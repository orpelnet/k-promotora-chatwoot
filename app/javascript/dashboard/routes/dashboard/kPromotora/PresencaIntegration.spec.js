import { flushPromises, mount } from '@vue/test-utils';
import PresencaIntegration from './PresencaIntegration.vue';
import api from 'dashboard/api/kPromotora';
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canChangeNative: () => true }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { workspace: vi.fn(), prepareWorkspace: vi.fn() },
}));
it('stages credentials for identity confirmation and immediately clears the password field', async () => {
  api.workspace.mockResolvedValue({
    data: {
      project: '11111111-1111-4111-8111-111111111111',
      version: 0,
      account: 'synthetic',
      apiBaseUrl: 'https://example.test',
      tenantId: '',
      configured: false,
    },
  });
  api.prepareWorkspace.mockResolvedValue({
    data: { command: { id: 'synthetic', payload: { draftId: 'synthetic' } } },
  });
  const wrapper = mount(PresencaIntegration, {
    props: { accountId: '1' },
    global: {
      stubs: {
        Dialog: {
          name: 'Dialog',
          methods: { open() {}, close() {} },
          template: '<div><slot /></div>',
        },
        Button: { props: ['label'], template: '<button>{{label}}</button>' },
        Banner: { template: '<aside><slot /></aside>' },
        HubCommandSubmission: {
          name: 'HubCommandSubmission',
          props: ['command'],
          template: '<div />',
        },
      },
    },
  });
  await flushPromises();
  await wrapper
    .findAll('button')
    .find(button => button.text() === 'K_PROMOTORA.PRESENCA.CONFIGURE')
    .trigger('click');
  await wrapper.find('input[type=password]').setValue('synthetic-api-key');
  await wrapper
    .find('input[maxlength="300"]')
    .setValue('Reviewed synthetic credentials');
  wrapper.findComponent({ name: 'Dialog' }).vm.$emit('confirm');
  await flushPromises();
  expect(api.prepareWorkspace.mock.calls[0][1]).toMatchObject({
    action: 'integration.presenca.configure',
    input: { token: 'synthetic-api-key', reviewed: true },
  });
  expect(wrapper.find('input[type=password]').element.value).toBe('');
  const command = wrapper
    .findComponent({ name: 'HubCommandSubmission' })
    .props('command');
  expect(JSON.stringify(command)).not.toContain('synthetic-api-key');
  wrapper.unmount();
});
