import { mount } from '@vue/test-utils';
import ImportUploadDialog from './ImportUploadDialog.vue';
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
const render = () =>
  mount(ImportUploadDialog, {
    props: { show: false, busy: false },
    global: {
      stubs: {
        Dialog: {
          name: 'Dialog',
          props: ['disableConfirmButton'],
          emits: ['confirm', 'close'],
          methods: { open() {}, close() {} },
          template:
            '<section><slot /><button :disabled="disableConfirmButton" @click="$emit(\'confirm\')">Confirm</button></section>',
        },
        Icon: true,
        Banner: { template: '<aside><slot /></aside>' },
        Button: { template: '<button />' },
      },
    },
  });
async function select(wrapper, file) {
  Object.defineProperty(wrapper.find('input[type=file]').element, 'files', {
    value: [file],
    configurable: true,
  });
  await wrapper.find('input[type=file]').trigger('change');
}
it('submits the selected File only for preview and clears it after closing', async () => {
  const wrapper = render();
  await wrapper.setProps({ show: true });
  const file = new File(['synthetic operational CSV'], 'leads.csv', {
    type: 'text/csv',
  });
  await select(wrapper, file);
  expect(wrapper.text()).toContain('leads.csv');
  wrapper.findComponent({ name: 'Dialog' }).vm.$emit('confirm');
  expect(wrapper.emitted('upload')).toEqual([[file]]);
  await wrapper.setProps({ show: false });
  expect(wrapper.text()).not.toContain('leads.csv');
  expect(
    wrapper.findComponent({ name: 'Dialog' }).props('disableConfirmButton')
  ).toBe(true);
  wrapper.unmount();
});
it('rejects wrong extensions and oversized files before upload', async () => {
  const wrapper = render();
  await select(wrapper, new File(['synthetic'], 'leads.json'));
  expect(wrapper.find('[role=alert]').text()).toContain('INVALID_FILE');
  const file = new File(['synthetic'], 'leads.csv');
  Object.defineProperty(file, 'size', { value: 10 * 1024 * 1024 + 1 });
  await select(wrapper, file);
  expect(wrapper.find('[role=alert]').text()).toContain('TOO_LARGE');
  expect(
    wrapper.findComponent({ name: 'Dialog' }).props('disableConfirmButton')
  ).toBe(true);
  expect(wrapper.emitted('upload')).toBeUndefined();
  wrapper.unmount();
});
