import { ref, computed, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import api from 'dashboard/api/kPromotora';

// This cache only controls navigation. Every backend request checks the live grant.
const capabilities = ref([]);
const readOnly = ref(true);
let loadedIdentity = '';
let requestVersion = 0;

export function useKPromotoraAccess() {
  const accountId = useMapGetter('getCurrentAccountId');
  const userId = useMapGetter('getCurrentUserID');

  watch(
    [accountId, userId],
    async ([account, user]) => {
      const identity = `${account}:${user}`;
      if (loadedIdentity === identity) return;
      loadedIdentity = identity;
      requestVersion += 1;
      const version = requestVersion;
      capabilities.value = [];
      readOnly.value = true;
      if (!account || !user) return;
      try {
        const { data } = await api.capabilities(account);
        if (version === requestVersion) {
          capabilities.value = data.capabilities;
          readOnly.value = data.readOnly !== false;
        }
      } catch {
        // An unavailable backend never grants local access.
      }
    },
    { immediate: true }
  );

  return {
    canOpenWorkerSignature: computed(() =>
      capabilities.value.includes('proposal:sign')
    ),
    canReadHub: computed(() => capabilities.value.includes('hub:read')),
    canConfigureHub: computed(
      () => !readOnly.value && capabilities.value.includes('hub:configure')
    ),
    canPublishHub: computed(
      () => !readOnly.value && capabilities.value.includes('hub:publish')
    ),
    canReadOverview: computed(() =>
      capabilities.value.includes('overview:read')
    ),
    canReadConversation: computed(() =>
      capabilities.value.includes('conversation:read')
    ),
  };
}
