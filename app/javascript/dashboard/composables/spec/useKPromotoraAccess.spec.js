import { mount, flushPromises } from '@vue/test-utils';
import { ref } from 'vue';
import api from 'dashboard/api/kPromotora';
import { useKPromotoraAccess } from '../useKPromotoraAccess';

const identity = vi.hoisted(() => ({ account: null, user: null }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: key =>
    key === 'getCurrentAccountId' ? identity.account : identity.user,
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { capabilities: vi.fn() },
}));

describe('K Promotora navigation access', () => {
  it('deduplicates capability reads and discards grants from an old identity', async () => {
    identity.account = ref('1');
    identity.user = ref('12');
    let finishFirst;
    api.capabilities.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finishFirst = resolve;
        })
    );
    const component = { setup: useKPromotoraAccess, template: '<div />' };
    const first = mount(component);
    const second = mount(component);
    expect(api.capabilities).toHaveBeenCalledTimes(1);

    api.capabilities.mockResolvedValueOnce({ data: { capabilities: [] } });
    identity.account.value = '2';
    await flushPromises();
    finishFirst({
      data: { capabilities: ['overview:read', 'conversation:read'] },
    });
    await flushPromises();
    expect(first.vm.canReadOverview).toBe(false);
    expect(second.vm.canReadConversation).toBe(false);

    api.capabilities.mockResolvedValueOnce({
      data: {
        capabilities: [
          'overview:read',
          'imports:read',
          'imports:upload',
          'imports:confirm',
          'leads:read',
          'leads:edit',
          'proposal:send',
        ],
        csvEnabled: true,
        operationsEnabled: true,
        readOnly: true,
      },
    });
    identity.account.value = '3';
    await flushPromises();
    expect(first.vm.canReadOverview).toBe(true);
    expect(first.vm.canReadImports).toBe(true);
    expect(first.vm.canUploadImports).toBe(true);
    expect(first.vm.canConfirmImports).toBe(false);
    expect(first.vm.canUseNative('leads:read')).toBe(true);
    expect(first.vm.canChangeNative('leads:edit')).toBe(false);
    expect(first.vm.canChangeNative('proposal:send')).toBe(false);
    api.capabilities.mockResolvedValueOnce({
      data: {
        capabilities: [
          'imports:read',
          'imports:confirm',
          'leads:edit',
          'proposal:send',
        ],
        signatureSendingEnabled: true,
        operationsEnabled: true,
        csvEnabled: true,
        readOnly: false,
      },
    });
    identity.account.value = '4';
    await flushPromises();
    expect(first.vm.canConfirmImports).toBe(true);
    expect(first.vm.canChangeNative('leads:edit')).toBe(true);
    expect(first.vm.canChangeNative('proposal:send')).toBe(true);
    expect(first.vm.canUploadImports).toBe(false);
    identity.user.value = null;
    await flushPromises();
    expect(first.vm.canReadOverview).toBe(false);
    expect(first.vm.canChangeNative('leads:edit')).toBe(false);
    expect(first.vm.canReadImports).toBe(false);
    expect(first.vm.canConfirmImports).toBe(false);
    first.unmount();
    second.unmount();
  });
});
