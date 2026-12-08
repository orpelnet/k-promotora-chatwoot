<script setup>
import { computed, ref, watch, onBeforeUnmount } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import HubCommandSubmission from './HubCommandSubmission.vue';
const route = useRoute();
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const state = ref(null);
const command = ref(null);
const busy = ref(false);
const error = ref('');
const token = ref('');
const blankForm = () => ({
  account: '',
  page: '',
  instagram: '',
  category: 'FINANCIAL_PRODUCTS_SERVICES',
  apiVersion: 'v25.0',
  destination: '',
  budgetCap: '0.00',
});
const form = ref(blankForm());
const fields = ['account', 'page', 'instagram', 'destination', 'budgetCap'];
const editingDisabled = computed(
  () =>
    busy.value ||
    Boolean(command.value) ||
    !canChangeNative('marketing:configure')
);
const pendingEdits = computed(
  () =>
    Boolean(token.value) ||
    !state.value?.connection ||
    Object.entries(form.value).some(
      ([key, value]) =>
        value !==
        state.value.connection[
          { apiVersion: 'api_version', budgetCap: 'budget_cap' }[key] ?? key
        ]
    )
);
let generation = 0;
async function load() {
  generation += 1;
  const version = generation;
  state.value = null;
  command.value = null;
  token.value = '';
  form.value = blankForm();
  busy.value = true;
  error.value = '';
  try {
    const { data } = await api.searchWorkspace(
      String(route.params.accountId),
      'marketing',
      {}
    );
    if (version !== generation) return;
    state.value = data.meta ?? { enabled: false };
    const c = data.meta?.connection;
    if (c)
      form.value = {
        account: c.account,
        page: c.page,
        instagram: c.instagram,
        category: c.category,
        apiVersion: c.api_version,
        destination: c.destination,
        budgetCap: c.budget_cap,
      };
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function prepare(kind) {
  if (
    busy.value ||
    !canChangeNative('marketing:configure') ||
    !state.value?.enabled
  )
    return;
  generation += 1;
  const version = generation;
  busy.value = true;
  error.value = '';
  command.value = null;
  const input =
    kind === 'configure'
      ? {
          version: state.value.connection?.revision ?? 0,
          ...form.value,
          ...(token.value ? { token: token.value } : {}),
        }
      : { version: state.value.connection.revision };
  try {
    const { data } = await api.prepareWorkspace(
      String(route.params.accountId),
      {
        id: crypto.randomUUID(),
        action: `marketing.meta.${kind}`,
        target: state.value.project,
        input,
        reason: t('K_PROMOTORA.META.CONFIG_REASON'),
      }
    );
    if (version === generation) command.value = data.command;
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) {
      token.value = '';
      busy.value = false;
    }
  }
}
watch(() => route.params.accountId, load, { immediate: true });
onBeforeUnmount(() => {
  generation += 1;
  token.value = '';
});
</script>

<template>
  <section
    class="flex h-full min-h-0 min-w-0 w-full flex-1 flex-col gap-4 overflow-y-auto bg-n-surface-1 p-6 lg:p-8"
  >
    <h1 class="text-heading-1 text-n-slate-12">
      {{ t('K_PROMOTORA.META.TITLE') }}
    </h1>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.META.CONNECTION_HELP') }}
    </p>
    <Button
      class="self-start shrink-0"
      size="sm"
      :label="t('K_PROMOTORA.META.REFRESH')"
      :disabled="busy"
      @click="load"
    />
    <p v-if="error" role="alert">{{ t(error) }}</p>
    <p v-if="state && !state.enabled">{{ t('K_PROMOTORA.META.DISABLED') }}</p>
    <template v-if="state?.enabled">
      <p v-if="state.check" role="status">
        {{ t(`K_PROMOTORA.META.STATES.${state.check.state}`) }}
      </p>
      <p v-if="state.check?.state === 'failed'" class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.META.CHECK_FAILED') }}
      </p>
      <p role="status">
        {{
          t(
            state.connection?.verified
              ? 'K_PROMOTORA.META.VERIFIED'
              : state.connection
                ? 'K_PROMOTORA.META.CONFIGURED'
                : 'K_PROMOTORA.META.NOT_CONFIGURED'
          )
        }}
      </p>
      <p v-if="!state.writes" class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.META.WRITES_OFF') }}
      </p>
      <form
        class="grid gap-4 md:grid-cols-2"
        autocomplete="off"
        @submit.prevent="prepare('configure')"
      >
        <Input
          v-for="field in fields"
          :key="field"
          v-model="form[field]"
          :name="field"
          :label="t(`K_PROMOTORA.META.FIELDS.${field}`)"
          :disabled="editingDisabled"
          :required="field !== 'instagram'"
          :maxlength="field === 'budgetCap' ? 13 : 30"
        />
        <div class="flex flex-col gap-2">
          <label for="meta-category" class="text-heading-3 text-n-slate-12">{{
            t('K_PROMOTORA.META.FIELDS.category')
          }}</label>
          <Select
            id="meta-category"
            v-model="form.category"
            :disabled="editingDisabled"
            :aria-label="t('K_PROMOTORA.META.FIELDS.category')"
            :options="[
              {
                value: 'FINANCIAL_PRODUCTS_SERVICES',
                label: t('K_PROMOTORA.META.FINANCIAL'),
              },
              { value: 'NONE', label: t('K_PROMOTORA.META.NO_CATEGORY') },
            ]"
          />
        </div>
        <Input
          v-model="form.apiVersion"
          :label="t('K_PROMOTORA.META.FIELDS.apiVersion')"
          :disabled="editingDisabled"
          pattern="v[0-9]+\.0"
          maxlength="8"
          required
        />
        <Input
          v-model="token"
          class="md:col-span-2"
          name="meta-token"
          type="password"
          autocomplete="new-password"
          maxlength="4096"
          :label="t('K_PROMOTORA.META.TOKEN')"
          :message="t('K_PROMOTORA.META.TOKEN_HELP')"
          :disabled="editingDisabled"
          :placeholder="
            t(
              state.connection
                ? 'K_PROMOTORA.META.KEEP_TOKEN'
                : 'K_PROMOTORA.META.NEW_TOKEN'
            )
          "
          :required="!state.connection"
        />
        <Button
          v-if="canChangeNative('marketing:configure')"
          class="self-start shrink-0"
          size="sm"
          type="submit"
          :disabled="editingDisabled"
          :label="t('K_PROMOTORA.META.SAVE')"
        />
      </form>
      <Button
        v-if="state.connection && canChangeNative('marketing:configure')"
        class="self-start shrink-0"
        size="sm"
        :disabled="busy || Boolean(command) || pendingEdits"
        :label="t('K_PROMOTORA.META.VALIDATE')"
        @click="prepare('validate')"
      />
    </template>
    <Button
      v-if="command"
      class="self-start shrink-0"
      size="sm"
      :label="t('K_PROMOTORA.META.EDIT_SETTINGS')"
      @click="command = null"
    />
    <HubCommandSubmission
      v-if="command"
      :account-id="String(route.params.accountId)"
      :command="command"
      return-route="settings_integrations_k_promotora_meta"
    />
  </section>
</template>
