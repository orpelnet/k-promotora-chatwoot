import { flushPromises, mount } from '@vue/test-utils';
import { webcrypto, createHash } from 'node:crypto';
import { Blob as NodeBlob } from 'node:buffer';
import { reactive } from 'vue';
import MarketingCreatives from './MarketingCreatives.vue';
import api from 'dashboard/api/kPromotora';
const access = reactive({ edit: true, approve: true });
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({
    canChangeNative: cap =>
      cap === 'marketing:approve' ? access.approve : access.edit,
  }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: {
    creativeMedia: vi.fn(),
    creativeUpload: vi.fn(),
    creativeLibrary: vi.fn(),
  },
}));
const bytes = Buffer.from('synthetic raster');
const sha = createHash('sha256').update(bytes).digest('hex');
const asset = {
  id: '11111111-1111-4111-8111-111111111111',
  checksum: sha,
  mime: 'image/png',
  width: 600,
  height: 600,
  source_reference: 'synthetic:license',
};
const detail = () => ({
  id: '22222222-2222-4222-8222-222222222222',
  version: 2,
  editable: true,
  assets: [asset],
  brief: {
    assetId: asset.id,
    title: 'Synthetic title',
    copy: 'Subject to analysis.',
    source: { reference: 'synthetic commercial source', facts: [] },
  },
  approval: { selectedAsset: asset, packageHash: 'a'.repeat(64) },
});
const render = (props = {}) =>
  mount(MarketingCreatives, {
    props: { accountId: '1', detail: detail(), ...props },
    global: {
      stubs: {
        Button: {
          props: ['label', 'disabled'],
          template: '<button :disabled="disabled">{{label}}</button>',
        },
      },
    },
  });
const click = (wrapper, key) =>
  wrapper
    .findAll('button')
    .find(button => button.text() === `K_PROMOTORA.CREATIVES.${key}`)
    .trigger('click');
beforeEach(() => {
  vi.resetAllMocks();
  access.edit = true;
  access.approve = true;
  vi.stubGlobal('crypto', webcrypto);
  URL.createObjectURL = vi.fn(() => 'blob:synthetic-preview');
  URL.revokeObjectURL = vi.fn();
  api.creativeMedia.mockResolvedValue({
    data: new NodeBlob([bytes], { type: 'image/png' }),
  });
});
afterEach(() => vi.unstubAllGlobals());
it('approves only the verified preview with the exact saved version and package hash', async () => {
  const wrapper = render();
  await flushPromises();
  await vi.waitFor(() => expect(wrapper.find('img').exists()).toBe(true));
  await wrapper.find('img').trigger('load');
  await wrapper
    .find('#creative-reason')
    .setValue('Reviewed image, text and source');
  await wrapper.find('[data-test=rights]').setValue(true);
  await wrapper.find('[data-test=visual]').setValue(true);
  await wrapper.find('[data-test=commercial]').setValue(true);
  await click(wrapper, 'APPROVE');
  expect(wrapper.emitted('review')[0][0]).toEqual({
    action: 'marketing.approve',
    target: detail().id,
    input: {
      version: 2,
      packageHash: 'a'.repeat(64),
      visualReviewed: true,
      commercialReviewed: true,
      rightsConfirmed: true,
      sourceReference: 'synthetic:license',
    },
    reason: 'Reviewed image, text and source',
  });
  wrapper.unmount();
  expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:synthetic-preview');
});
it('blocks approval while an automatic launch has an unresolved revision', async () => {
  const current = detail();
  current.approval.launchReady = false;
  const wrapper = render({ detail: current });
  await flushPromises();
  await vi.waitFor(() => expect(wrapper.find('img').exists()).toBe(true));
  await wrapper.find('img').trigger('load');
  await wrapper
    .find('#creative-reason')
    .setValue('Reviewed image, text and source');
  await wrapper.find('[data-test=rights]').setValue(true);
  await wrapper.find('[data-test=visual]').setValue(true);
  await wrapper.find('[data-test=commercial]').setValue(true);
  const button = wrapper
    .findAll('button')
    .find(item => item.text() === 'K_PROMOTORA.CREATIVES.APPROVE');
  expect(button.attributes('disabled')).toBeDefined();
  await click(wrapper, 'APPROVE');
  expect(wrapper.emitted('review')).toBeUndefined();
  wrapper.unmount();
});
it('refuses mismatched file bytes and unsaved draft changes', async () => {
  api.creativeMedia.mockResolvedValueOnce({
    data: new NodeBlob(['different bytes'], { type: 'image/png' }),
  });
  const wrapper = render();
  await flushPromises();
  await vi.waitFor(() =>
    expect(wrapper.find('[role=alert]').exists()).toBe(true)
  );
  expect(wrapper.find('img').exists()).toBe(false);
  expect(wrapper.find('[role=alert]').text()).toBe(
    'K_PROMOTORA.CREATIVES.INVALID'
  );
  await wrapper.setProps({ dirty: true });
  await click(wrapper, 'APPROVE');
  expect(wrapper.emitted('review')).toBeUndefined();
  wrapper.unmount();
});
it('discards late media after changing account and never reuses the old preview', async () => {
  let finish;
  api.creativeMedia.mockReturnValueOnce(
    new Promise(resolve => {
      finish = resolve;
    })
  );
  const wrapper = render();
  await flushPromises();
  await wrapper.setProps({ accountId: '2' });
  await flushPromises();
  await vi.waitFor(() => expect(wrapper.find('img').exists()).toBe(true));
  finish({ data: new NodeBlob(['wrong old bytes'], { type: 'image/png' }) });
  await flushPromises();
  expect(api.creativeMedia).toHaveBeenLastCalledWith(
    '2',
    detail().id,
    asset.id
  );
  expect(URL.createObjectURL).toHaveBeenCalledTimes(1);
  expect(wrapper.find('[role=alert]').exists()).toBe(false);
  wrapper.unmount();
});
it('stages upload bytes and reviews only the immutable upload reference', async () => {
  vi.stubGlobal(
    'FileReader',
    class {
      readAsDataURL() {
        this.result = 'data:image/png;base64,c3ludGhldGlj';
        this.onload();
      }
    }
  );
  api.creativeUpload.mockResolvedValue({
    data: { id: '33333333-3333-4333-8333-333333333333', checksum: sha },
  });
  const wrapper = render();
  await flushPromises();
  await vi.waitFor(() => expect(wrapper.find('img').exists()).toBe(true));
  Object.defineProperty(wrapper.find('#creative-file').element, 'files', {
    value: [new File(['synthetic'], 'test.png', { type: 'image/png' })],
  });
  await wrapper.find('#creative-file').trigger('change');
  await wrapper.find('#creative-source').setValue('synthetic usage permission');
  await wrapper.find('[data-test=rights]').setValue(true);
  await wrapper
    .find('#creative-reason')
    .setValue('Reviewed final creative upload');
  await click(wrapper, 'UPLOAD');
  await flushPromises();
  expect(api.creativeUpload).toHaveBeenCalledWith(
    '1',
    detail().id,
    expect.objectContaining({
      version: 2,
      base64: 'c3ludGhldGlj',
      rightsConfirmed: true,
    })
  );
  expect(wrapper.emitted('review')[0][0].input).toEqual({
    version: 2,
    uploadId: '33333333-3333-4333-8333-333333333333',
    checksum: sha,
  });
  wrapper.unmount();
});

it('clears review attestations and blocks approval while the campaign has unsaved edits', async () => {
  const wrapper = render();
  await vi.waitFor(() => expect(wrapper.find('img').exists()).toBe(true));
  await wrapper.find('img').trigger('load');
  await wrapper
    .find('#creative-reason')
    .setValue('Reviewed exact saved package');
  await wrapper.find('[data-test=rights]').setValue(true);
  await wrapper.find('[data-test=visual]').setValue(true);
  await wrapper.find('[data-test=commercial]').setValue(true);
  await wrapper.setProps({ dirty: true });
  expect(wrapper.find('[data-test=visual]').element.checked).toBe(false);
  await click(wrapper, 'APPROVE');
  expect(wrapper.emitted('review')).toBeUndefined();
  wrapper.unmount();
});
