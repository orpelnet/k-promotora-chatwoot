<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import ImportBatch from './ImportBatch.vue';
import ImportPolicy from './ImportPolicy.vue';
import ImportUploadDialog from './ImportUploadDialog.vue';

const route = useRoute();
const { t } = useI18n();
const { canUploadImports, canConfirmImports, canSetImportPolicy } =
  useKPromotoraAccess();
const state = ref(null);
const batch = ref(null);
const showUpload = ref(false);
const busy = ref(false);
const error = ref('');
let version = 0;
function failureMessage(failure) {
  if (failure.response?.status === 403) return 'K_PROMOTORA.FORBIDDEN';
  if ([409, 422, 413].includes(failure.response?.status))
    return 'K_PROMOTORA.IMPORTS.INVALID';
  return 'K_PROMOTORA.UNAVAILABLE';
}
async function load() {
  version += 1;
  const current = version;
  const accountId = route.params.accountId;
  busy.value = true;
  state.value = null;
  batch.value = null;
  showUpload.value = false;
  error.value = '';
  try {
    const { data } = await api.imports(accountId);
    if (current === version) state.value = data;
  } catch (failure) {
    if (current === version) error.value = failureMessage(failure);
  } finally {
    if (current === version) busy.value = false;
  }
}
async function openBatch(id) {
  version += 1;
  const current = version;
  busy.value = true;
  error.value = '';
  batch.value = null;
  try {
    const { data } = await api.importBatch(route.params.accountId, id);
    if (current === version) batch.value = data;
  } catch (failure) {
    if (current === version) error.value = failureMessage(failure);
  } finally {
    if (current === version) busy.value = false;
  }
}
async function upload(file) {
  if (busy.value || !file) return;
  version += 1;
  const current = version;
  const accountId = route.params.accountId;
  busy.value = true;
  batch.value = null;
  error.value = '';
  try {
    const { data } = await api.previewImport(accountId, file);
    if (current !== version) return;
    batch.value = data;
    showUpload.value = false;
    const history = await api.imports(accountId);
    if (current === version) state.value = history.data;
  } catch (failure) {
    if (current === version) error.value = failureMessage(failure);
  } finally {
    if (current === version) busy.value = false;
  }
}
watch(() => route.params.accountId, load, { immediate: true });
onBeforeUnmount(() => {
  version += 1;
  showUpload.value = false;
});
</script>

<template>
  <section
    class="flex h-full min-w-0 w-full flex-1 flex-col gap-5 overflow-y-auto bg-n-surface-1 p-6 lg:p-8"
  >
    <div class="flex flex-wrap items-center justify-between gap-3">
      <h1 class="text-heading-1 text-n-slate-12">
        {{ t('K_PROMOTORA.IMPORTS.TITLE') }}
      </h1>
      <div class="flex items-center gap-2">
        <Button
          size="sm"
          variant="faded"
          color="slate"
          icon="i-lucide-refresh-cw"
          :label="t('K_PROMOTORA.REFRESH')"
          :disabled="busy"
          @click="load"
        />
        <Button
          v-if="state?.enabled && canUploadImports"
          size="sm"
          icon="i-lucide-plus"
          :label="t('K_PROMOTORA.IMPORTS.NEW')"
          :disabled="busy"
          @click="showUpload = true"
        />
      </div>
    </div>
    <p class="text-sm text-n-slate-11">{{ t('K_PROMOTORA.IMPORTS.HELP') }}</p>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <p v-if="busy" role="status" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.IMPORTS.LOADING') }}
    </p>
    <template v-if="state?.enabled">
      <ImportUploadDialog
        v-if="canUploadImports"
        :show="showUpload"
        :busy="busy"
        @close="showUpload = false"
        @upload="upload"
      />
      <ImportBatch
        v-if="batch"
        :key="batch.id"
        :account-id="String(route.params.accountId)"
        :batch="batch"
        :can-confirm="canConfirmImports && !busy"
      />
      <ImportPolicy
        :key="route.params.accountId"
        :account-id="String(route.params.accountId)"
        :source-key="state.sourceKey"
        :policy="state.policy"
        :can-edit="canSetImportPolicy && !busy"
      />
      <h2 class="text-lg font-medium text-n-slate-12">
        {{ t('K_PROMOTORA.IMPORTS.QUEUE') }}
      </h2>
      <p class="text-sm text-n-slate-11">
        {{
          t('K_PROMOTORA.IMPORTS.RECEIVED', { count: state.registeredLeads })
        }}
      </p>
      <ul class="list-none space-y-2 text-sm text-n-slate-12">
        <li
          v-for="entry in state.queue"
          :key="`${entry.first_batch_id}:${entry.state}`"
        >
          {{ entry.first_batch_id }} ·
          {{ t(`K_PROMOTORA.HUB.STATES.${entry.state}`) }} · {{ entry.count }}
        </li>
      </ul>
      <h2 class="text-lg font-medium text-n-slate-12">
        {{ t('K_PROMOTORA.IMPORTS.HISTORY') }}
      </h2>
      <p v-if="!state.batches.length" class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.IMPORTS.EMPTY') }}
      </p>
      <ul class="list-none space-y-3">
        <li
          v-for="entry in state.batches"
          :key="entry.id"
          class="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-n-weak p-3 text-sm text-n-slate-12"
        >
          <span
            >{{ entry.exported_at }} · {{ entry.row_count }} ·
            {{ t(`K_PROMOTORA.IMPORTS.STATUS.${entry.status}`)
            }}<span v-if="entry.id === state.activeBatchId">
              · {{ t('K_PROMOTORA.IMPORTS.ACTIVE') }}</span
            ></span
          ><Button
            :label="t('K_PROMOTORA.IMPORTS.OPEN')"
            :disabled="busy"
            @click="openBatch(entry.id)"
          />
        </li>
      </ul>
    </template>
    <p v-else-if="state" role="status" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.IMPORTS.DISABLED') }}
    </p>
  </section>
</template>
