<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import Banner from 'dashboard/components-next/banner/Banner.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import HubCommandSubmission from './HubCommandSubmission.vue';
const props = defineProps({ accountId: { type: String, required: true } });
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const state = ref(null);
const token = ref('');
const tenantId = ref('');
const reason = ref('');
const busy = ref(false);
const error = ref('');
const dialog = ref(null);
const command = ref(null);
let version = 0;
async function load() {
  version += 1;
  const current = version;
  busy.value = true;
  state.value = null;
  error.value = '';
  token.value = '';
  command.value = null;
  try {
    const { data } = await api.workspace(
      props.accountId,
      'presenca-connection'
    );
    if (current === version) state.value = data;
  } catch {
    if (current === version) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (current === version) busy.value = false;
  }
}
function configure() {
  token.value = '';
  tenantId.value = state.value.tenantId;
  reason.value = '';
  error.value = '';
  dialog.value?.open();
}
async function review() {
  if (busy.value || !state.value || !canChangeNative('integrations:configure'))
    return;
  const current = version;
  busy.value = true;
  error.value = '';
  try {
    const { data } = await api.prepareWorkspace(props.accountId, {
      id: crypto.randomUUID(),
      action: 'integration.presenca.configure',
      target: state.value.project,
      reason: reason.value.trim(),
      input: {
        version: state.value.version,
        tenantId: tenantId.value.trim(),
        reviewed: true,
        ...(token.value ? { token: token.value.trim() } : {}),
      },
    });
    if (current === version) {
      command.value = data.command;
      dialog.value?.close();
    }
  } catch {
    if (current === version) error.value = 'K_PROMOTORA.WORKSPACE.CHANGED';
  } finally {
    if (current === version) {
      token.value = '';
      busy.value = false;
    }
  }
}
watch(() => props.accountId, load, { immediate: true });
onBeforeUnmount(() => {
  version += 1;
  token.value = '';
});
</script>

<template>
  <section class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <div class="flex flex-wrap items-center justify-between gap-3">
      <div class="flex flex-col gap-1">
        <h2 class="text-heading-3 text-n-slate-12">
          {{ t('K_PROMOTORA.PRESENCA.TITLE') }}
        </h2>
        <p v-if="state" class="mb-0 text-sm text-n-slate-11">
          {{
            t(
              state.configured
                ? 'K_PROMOTORA.PRESENCA.CONFIGURED'
                : 'K_PROMOTORA.PRESENCA.MISSING'
            )
          }}
        </p>
      </div>
      <div class="flex items-center gap-2">
        <Button
          size="sm"
          variant="ghost"
          color="slate"
          :label="t('K_PROMOTORA.REFRESH')"
          :disabled="busy"
          @click="load"
        />
        <Button
          v-if="state && canChangeNative('integrations:configure')"
          size="sm"
          icon="i-lucide-settings-2"
          :label="t('K_PROMOTORA.PRESENCA.CONFIGURE')"
          :disabled="busy"
          @click="configure"
        />
      </div>
    </div>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="accountId"
      :command="command"
    />
    <Dialog
      ref="dialog"
      width="2xl"
      overflow-y-auto
      :title="t('K_PROMOTORA.PRESENCA.TITLE')"
      :confirm-button-label="t('K_PROMOTORA.COMMAND.REVIEW')"
      :disable-confirm-button="
        busy ||
        reason.trim().length < 10 ||
        (!state?.configured && !token.trim())
      "
      :disable-close="busy"
      :is-loading="busy"
      @confirm="review"
      @close="token = ''"
    >
      <div v-if="state" class="flex flex-col gap-5">
        <Input
          :model-value="state.apiBaseUrl"
          :label="t('K_PROMOTORA.PRESENCA.ENDPOINT')"
          disabled
        />
        <Input
          :model-value="state.account"
          :label="t('K_PROMOTORA.PRESENCA.ACCOUNT')"
          disabled
        />
        <Input
          v-model="token"
          type="password"
          autocomplete="new-password"
          :label="t('K_PROMOTORA.PRESENCA.API_KEY')"
          :message="t('K_PROMOTORA.PRESENCA.KEY_HELP')"
          :disabled="busy"
        />
        <Input
          v-model="tenantId"
          autocomplete="off"
          :label="t('K_PROMOTORA.PRESENCA.TENANT')"
          :disabled="busy"
        />
        <Input
          v-model="reason"
          :label="t('K_PROMOTORA.COMMAND.REASON')"
          maxlength="300"
          :disabled="busy"
        />
        <Banner>{{ t('K_PROMOTORA.PRESENCA.HELP') }}</Banner>
        <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
          {{ t(error) }}
        </p>
      </div>
    </Dialog>
  </section>
</template>
