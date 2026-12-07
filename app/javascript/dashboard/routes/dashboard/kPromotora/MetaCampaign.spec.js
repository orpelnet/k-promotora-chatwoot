import { mount } from '@vue/test-utils';
import MetaCampaign from './MetaCampaign.vue';
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canChangeNative: () => true }),
}));
const global = {
  stubs: {
    Button: {
      props: ['label', 'disabled'],
      template: '<button :disabled="disabled">{{label}}</button>',
    },
  },
};
const detail = () => ({
  id: 'synthetic',
  version: 3,
  review: 'APPROVED',
  delivery: 'CREATED_PAUSED',
  remote: { campaign: '1', adset: '2', creative: '3', ad: '4' },
  approval: { packageHash: 'a'.repeat(64), matchesApproval: true },
  meta: {
    enabled: true,
    writes: true,
    activation: true,
    bindingReady: true,
    commands: [],
    connection: { revision: 2, verified: true },
    observation: {
      id: 'preview-1',
      observed_at: new Date().toISOString(),
      previews: [
        {
          format: 'INSTAGRAM_STANDARD',
          url: 'https://www.facebook.com/ads/api/preview_iframe.php?id=synthetic',
        },
        {
          format: 'MOBILE_FEED_STANDARD',
          url: ['javascript', 'alert(1)'].join(':'),
        },
      ],
    },
  },
});
it('requires exact preview and budget attestations and clears them when the preview changes', async () => {
  const w = mount(MetaCampaign, { props: { detail: detail() }, global });
  await w
    .find('input[maxlength="300"]')
    .setValue('Reviewed synthetic operation');
  const checks = w.findAll('input[type="checkbox"]');
  await Promise.all(checks.map(c => c.setValue(true)));
  const activate = () =>
    w.findAll('button').find(b => b.text().endsWith('ACTIONS.activate'));
  expect(activate().attributes('disabled')).toBeUndefined();
  await activate().trigger('click');
  expect(w.emitted('review')[0][0].input).toMatchObject({
    version: 3,
    previewId: 'preview-1',
    previewReviewed: true,
    budgetConfirmed: true,
  });
  expect(w.findAll('a')[1].attributes('href')).toBeUndefined();
  const next = detail();
  next.meta.observation.id = 'preview-2';
  await w.setProps({ detail: next });
  expect(activate().attributes('disabled')).toBeDefined();
  w.unmount();
});
it('blocks remote operations while there are unsaved changes or runtime writes are disabled', async () => {
  const current = detail();
  current.meta.writes = false;
  const w = mount(MetaCampaign, {
    props: { detail: current, dirty: true },
    global,
  });
  await w
    .find('input[maxlength="300"]')
    .setValue('Reviewed synthetic operation');
  expect(
    w.findAll('button').every(b => b.attributes('disabled') !== undefined)
  ).toBe(true);
  w.unmount();
});
it('requires a new preview after its review window expires', async () => {
  const current = detail();
  current.meta.observation.observed_at = new Date(
    Date.now() - 901000
  ).toISOString();
  const w = mount(MetaCampaign, { props: { detail: current }, global });
  await w
    .find('input[maxlength="300"]')
    .setValue('Reviewed synthetic operation');
  await Promise.all(
    w.findAll('input[type="checkbox"]').map(c => c.setValue(true))
  );
  const button = w
    .findAll('button')
    .find(b => b.text().endsWith('ACTIONS.activate'));
  expect(button.attributes('disabled')).toBeDefined();
  w.unmount();
});
