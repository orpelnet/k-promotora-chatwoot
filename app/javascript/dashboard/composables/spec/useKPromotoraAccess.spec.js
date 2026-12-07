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
      data: { capabilities: ['overview:read'] },
    });
    identity.account.value = '3';
    await flushPromises();
    expect(first.vm.canReadOverview).toBe(true);
    identity.user.value = null;
    await flushPromises();
    expect(first.vm.canReadOverview).toBe(false);
    first.unmount();
    second.unmount();
  });
});
