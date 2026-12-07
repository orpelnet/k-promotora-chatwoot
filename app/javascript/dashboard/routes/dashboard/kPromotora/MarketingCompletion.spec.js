import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import { webcrypto, createHash } from 'node:crypto';
import MarketingMessages from './MarketingMessages.vue';
import CoreCampaigns from './CoreCampaigns.vue';
import ContentStudio from './ContentStudio.vue';
import MarketingEfficiency from './MarketingEfficiency.vue';
import api from 'dashboard/api/kPromotora';
const route = reactive({ params: { accountId: '1' } });
vi.mock('vue-router', () => ({ useRoute: () => route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canChangeNative: () => true }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: {
    messages: vi.fn(),
    messageOptions: vi.fn(),
    hubCommandStatus: vi.fn(),
    applyMessageDecision: vi.fn(),
    saveMessagePlan: vi.fn(),
    workspace: vi.fn(),
    searchWorkspace: vi.fn(),
    prepareWorkspace: vi.fn(),
    contentUpload: vi.fn(),
    contentMedia: vi.fn(),
    creativeMedia: vi.fn(),
  },
}));
vi.mock('dashboard/api/contacts', () => ({ default: { search: vi.fn() } }));
const global = {
  stubs: {
    Button: {
      props: ['label', 'disabled'],
      template: '<button :disabled="disabled">{{label}}</button>',
    },
    MarketingNavigation: true,
    MarketingPage: {
      props: ['title', 'description'],
      template:
        '<section><h1>{{title}}</h1><p>{{description}}</p><slot/></section>',
    },
    MarketingConsent: true,
    TemplateFields: true,
    MessagePreviewCard: true,
    HubCommandSubmission: {
      props: ['command'],
      template: '<div data-test="confirmation" />',
    },
  },
};
const button = (w, label) => w.findAll('button').find(b => b.text() === label);
const plan = () => ({
  id: '11111111-1111-4111-8111-111111111111',
  revision: 1,
  digest: 'a'.repeat(64),
  state: 'draft',
  payload: {
    title: 'Saved campaign',
    message: 'Saved template preview',
    product: 'clt',
    inbox_id: 10,
    contact_ids: [12],
    scheduled_at: new Date(Date.now() + 3600000).toISOString(),
    template_params: {
      name: 'hello',
      language: 'pt_BR',
      processed_params: { body: {} },
    },
  },
  counts: {},
});
beforeEach(() => {
  vi.resetAllMocks();
  sessionStorage.clear();
  route.params.accountId = '1';
  api.prepareWorkspace.mockResolvedValue({
    data: {
      command: {
        id: 'synthetic-command',
        payload: { draftId: 'synthetic-command' },
      },
    },
  });
  api.messages.mockResolvedValue({
    data: { campaigns: [plan()], consents: [] },
  });
  api.messageOptions.mockResolvedValue({
    data: {
      inboxes: [{ id: 10, name: 'WhatsApp', templates: [] }],
      contacts: [{ id: 12, name: 'Synthetic contact' }],
      send_enabled: false,
    },
  });
});
it('messages approve the saved snapshot and reject edits before a fresh save', async () => {
  const w = mount(MarketingMessages, { global });
  await flushPromises();
  await button(w, 'Saved campaign · draft').trigger('click');
  await w
    .find('input[maxlength="500"]')
    .setValue('Reviewed synthetic campaign');
  await w.findAll('input[type="checkbox"]').at(-1).setValue(true);
  const approve = button(w, 'K_PROMOTORA.MESSAGES.APPROVE');
  expect(approve.attributes('disabled')).toBeUndefined();
  await approve.trigger('click');
  await flushPromises();
  expect(api.prepareWorkspace).toHaveBeenCalledWith(
    '1',
    expect.objectContaining({
      action: 'marketing.messages.approve',
      input: expect.objectContaining({ version: 1, digest: 'a'.repeat(64) }),
    })
  );
  await w.find('input[maxlength="160"]').setValue('Edited after review');
  expect(w.find('[data-test="confirmation"]').exists()).toBe(false);
  expect(approve.attributes('disabled')).toBeDefined();
  w.unmount();
});
it('messages discard late account responses and cannot schedule with runtime sending disabled', async () => {
  let finish;
  api.messages.mockReturnValueOnce(
    new Promise(resolve => {
      finish = resolve;
    })
  );
  const w = mount(MarketingMessages, { global });
  await flushPromises();
  route.params.accountId = '2';
  api.messages.mockResolvedValue({ data: { campaigns: [], consents: [] } });
  await flushPromises();
  finish({ data: { campaigns: [plan()], consents: [] } });
  await flushPromises();
  expect(w.text()).not.toContain('Saved campaign');
  expect(api.prepareWorkspace).not.toHaveBeenCalled();
  w.unmount();
});
it('Core campaigns keep dispatch locked and invalidate staged review when content changes', async () => {
  const row = {
    id: plan().id,
    revision: 1,
    digest: 'b'.repeat(64),
    review: 'draft',
    payload: {
      name: 'Core draft',
      inboxId: 10,
      channel: 'sms',
      product: 'clt',
      purpose: 'marketing',
      text: 'Saved SMS',
      contactIds: [12],
    },
    commands: [],
  };
  api.workspace.mockImplementation(async (account, resource, id) => {
    if (id === '00000000-0000-4000-8000-000000000000')
      return {
        data: { inboxes: [{ id: 10, channel: 'sms' }], smsMonthlyLimitUsd: 50 },
      };
    return { data: id ? row : { campaigns: [row], dispatchEnabled: false } };
  });

  const w = mount(CoreCampaigns, { global });
  await flushPromises();
  await button(w, 'Core draft').trigger('click');
  await flushPromises();
  await w.find('input[maxlength="500"]').setValue('Reviewed Core campaign');
  await w.find('input[type="checkbox"]').setValue(true);
  expect(
    button(w, 'K_PROMOTORA.CORE.ACTIONS.dispatch').attributes('disabled')
  ).toBeDefined();
  await button(w, 'K_PROMOTORA.CORE.ACTIONS.approve').trigger('click');
  await flushPromises();
  expect(w.find('[data-test="confirmation"]').exists()).toBe(true);
  await w.find('textarea').setValue('Updated text');
  expect(w.find('[data-test="confirmation"]').exists()).toBe(false);
  w.unmount();
});
it('studio renders its empty state and records only planned manual publication after exact approval', async () => {
  const item = {
    id: plan().id,
    revision: 1,
    digest: 'c'.repeat(64),
    state: 'approved',
    payload: {
      name: 'Reviewed story',
      product: 'clt',
      kind: 'image',
      destination: 'instagram_organic',
      caption: 'Caption',
      mediaIds: [],
      source: {
        reference: 'Synthetic commercial source',
        observedAt: new Date().toISOString(),
        expiresAt: new Date(Date.now() + 86400000).toISOString(),
      },
    },
    media: [],
  };
  api.workspace.mockImplementation(async (account, resource, id) => ({
    data: id ? item : { items: [item], organicPublishing: false },
  }));
  const w = mount(ContentStudio, { global });
  await flushPromises();
  expect(w.text()).toContain('K_PROMOTORA.STUDIO.HELP');
  await button(w, 'Reviewed story').trigger('click');
  await flushPromises();
  await w
    .findAll('input[maxlength="500"]')
    .at(-1)
    .setValue('Reviewed exact final files');
  await w.findAll('input[type="checkbox"]').at(-1).setValue(true);
  const planned = w.findAll('input[type="datetime-local"]').at(-1);
  await planned.setValue('2026-12-08T10:00');
  await button(w, 'K_PROMOTORA.STUDIO.ACTIONS.plan').trigger('click');
  await flushPromises();
  expect(api.prepareWorkspace).toHaveBeenCalledWith(
    '1',
    expect.objectContaining({
      action: 'marketing.content.plan',
      input: expect.objectContaining({ digest: item.digest, reviewed: true }),
    })
  );
  w.unmount();
});
it('efficiency shows credit and unknown revenue separately and keeps inference disabled by default', async () => {
  const row = {
    id: plan().id,
    revision: 1,
    name: 'Measured campaign',
    namespace: 'meta_ads',
    product: 'inss',
    media: {
      spend: '10.25',
      reach: '20',
      impressions: '30',
      inline_link_clicks: '2',
    },
    leads: 1,
    offers: 1,
    qualified: 1,
    submitted: 1,
    signed: 1,
    paid: 1,
    paidCredit: '1234.56',
    paidKnown: 1,
    paidMissing: 0,
    recommendations: [],
    evidenceHash: 'd'.repeat(64),
  };
  api.searchWorkspace.mockResolvedValue({
    data: {
      rows: [row],
      filters: { days: 30 },
      since: '2026-11-08',
      until: '2026-12-07',
      coverage: { total: 2, attributed: 1, unattributed: 1, configured: true },
      optimizationEnabled: false,
    },
  });
  api.workspace.mockResolvedValue({
    data: {
      version: 1,
      approval: { packageHash: 'e'.repeat(64) },
      optimizations: [],
    },
  });
  const w = mount(MarketingEfficiency, { global });
  await flushPromises();
  expect(w.text()).toContain('BRL 1234.56');
  expect(w.text()).toContain('BRL 10.25');
  await button(w, 'Measured campaign').trigger('click');
  await flushPromises();
  expect(
    button(w, 'K_PROMOTORA.EFFICIENCY.AI').attributes('disabled')
  ).toBeDefined();
  w.unmount();
});

it('studio imports an AI creative preserving source dates and resets rights across accounts', async () => {
  const bytes = new TextEncoder().encode('synthetic approved creative');
  const source = {
    reference: 'Original commercial source',
    observedAt: '2026-12-01T10:00:00.000Z',
    expiresAt: '2026-12-10T10:00:00.000Z',
  };
  api.workspace.mockImplementation(async (account, resource) => ({
    data:
      resource === 'content-studio'
        ? { items: [], aiPlans: [{ id: plan().id, name: 'AI plan' }] }
        : {
            id: plan().id,
            brief: {
              name: 'AI plan',
              product: 'inss',
              copy: 'Source copy',
              source,
              format: 'STORIES',
            },
            approval: {
              selectedAsset: {
                id: '22222222-2222-4222-8222-222222222222',
                checksum: createHash('sha256').update(bytes).digest('hex'),
                source_reference: 'Licensed synthetic creative',
              },
            },
          },
  }));
  api.creativeMedia.mockResolvedValue({
    data: { type: 'image/png', arrayBuffer: async () => bytes.buffer },
  });
  vi.stubGlobal('crypto', webcrypto);
  const w = mount(ContentStudio, { global });
  try {
    await flushPromises();
    w.findAllComponents({ name: 'Select' })[0].vm.$emit(
      'update:modelValue',
      plan().id
    );
    await flushPromises();
    await button(w, 'K_PROMOTORA.STUDIO.IMPORT_PLAN').trigger('click');
    await flushPromises();
    await vi.waitFor(() => {
      expect(w.find('input[maxlength="160"]').element.value).toBe('AI plan');
    });
    const times = w.findAll('input[type="datetime-local"]');
    expect(new Date(times[0].element.value).toISOString()).toBe(
      source.observedAt
    );
    expect(new Date(times[1].element.value).toISOString()).toBe(
      source.expiresAt
    );
    const rights = w.findAll('input[type="checkbox"]')[0];
    expect(rights.element.checked).toBe(false);
    await rights.setValue(true);
    route.params.accountId = '2';
    await flushPromises();
    expect(w.findAll('input[type="checkbox"]')[0].element.checked).toBe(false);
  } finally {
    w.unmount();
    vi.unstubAllGlobals();
  }
});
