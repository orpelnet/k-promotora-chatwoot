import { ref, computed, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import api from 'dashboard/api/kPromotora';

// This cache only controls navigation. Every backend request checks the live grant.
const capabilities = ref([]);
const readOnly = ref(true);
const csvEnabled = ref(false);
const operationsEnabled = ref(false);
const signatureSendingEnabled = ref(false);
const marketingEnabled = ref(false);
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
      csvEnabled.value = false;
      operationsEnabled.value = false;
      signatureSendingEnabled.value = false;
      marketingEnabled.value = false;
      if (!account || !user) return;
      try {
        const { data } = await api.capabilities(account);
        if (version === requestVersion) {
          capabilities.value = data.capabilities;
          csvEnabled.value = data.csvEnabled === true;
          operationsEnabled.value = data.operationsEnabled === true;
          signatureSendingEnabled.value = data.signatureSendingEnabled === true;
          marketingEnabled.value = data.marketingEnabled === true;
          readOnly.value = data.readOnly !== false;
        }
      } catch {
        // An unavailable backend never grants local access.
      }
    },
    { immediate: true }
  );

  return {
    canUseNative: capability =>
      (!capability.startsWith('marketing:') || marketingEnabled.value) &&
      operationsEnabled.value &&
      capabilities.value.includes(capability),
    canChangeNative: capability =>
      (!capability.startsWith('marketing:') || marketingEnabled.value) &&
      (capability !== 'proposal:send' || signatureSendingEnabled.value) &&
      operationsEnabled.value &&
      !readOnly.value &&
      capabilities.value.includes(capability),
    canReadImports: computed(
      () => csvEnabled.value && capabilities.value.includes('imports:read')
    ),
    canUploadImports: computed(
      () => csvEnabled.value && capabilities.value.includes('imports:upload')
    ),
    canConfirmImports: computed(
      () =>
        csvEnabled.value &&
        !readOnly.value &&
        capabilities.value.includes('imports:confirm')
    ),
    canSetImportPolicy: computed(
      () =>
        csvEnabled.value &&
        !readOnly.value &&
        capabilities.value.includes('imports:policy')
    ),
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
