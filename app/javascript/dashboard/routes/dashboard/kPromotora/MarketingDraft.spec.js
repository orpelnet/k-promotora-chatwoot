import { mount } from '@vue/test-utils';
import MarketingDraft from './MarketingDraft.vue';
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canChangeNative: () => true }),
}));
const render = editable =>
  mount(MarketingDraft, {
    props: {
      detail: {
        id: 'synthetic',
        version: 2,
        editable,
        brief: {
          product: 'clt',
          title: 'Synthetic title',
          source: {
            active: true,
            observedAt: '2026-12-01T12:34:56.789Z',
            facts: ['Synthetic fact'],
          },
        },
      },
    },
    global: {
      stubs: {
        Button: {
          props: ['label', 'disabled'],
          template: '<button :disabled="disabled">{{ label }}</button>',
        },
      },
    },
  });
it('preserves original source observation instead of renewing or truncating it during review', async () => {
  const wrapper = render(true);
  await wrapper
    .find('#marketing-reason')
    .setValue('Reviewed exact source and draft');
  await wrapper.find('form').trigger('submit');
  expect(wrapper.emitted('review')[0][0].input.brief.source.observedAt).toBe(
    '2026-12-01T12:34:56.789Z'
  );
  wrapper.unmount();
});
it('does not emit changes for remote or archived records', async () => {
  const wrapper = render(false);
  expect(wrapper.find('#marketing-title').attributes('disabled')).toBeDefined();
  await wrapper.find('form').trigger('submit');
  expect(wrapper.emitted('review')).toBeUndefined();
  wrapper.unmount();
});
