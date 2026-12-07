<script setup>
import { computed, ref, watch, onBeforeUnmount } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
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
  <section class="flex h-full min-h-0 flex-1 flex-col gap-4 overflow-auto p-6">
    <h1 class="text-xl font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.META.TITLE') }}
    </h1>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.META.CONNECTION_HELP') }}
    </p>
    <Button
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
        class="flex flex-col gap-3 max-w-2xl"
        autocomplete="off"
        @submit.prevent="prepare('configure')"
      >
        <label
          v-for="field in fields"
          :key="field"
          class="flex flex-col gap-1 text-sm text-n-slate-12"
        >
          {{ t(`K_PROMOTORA.META.FIELDS.${field}`) }}
          <input
            v-model="form[field]"
            :name="field"
            :disabled="editingDisabled"
            :required="field !== 'instagram'"
            :maxlength="field === 'budgetCap' ? 13 : 30"
          />
        </label>
        <label class="flex flex-col gap-1 text-sm text-n-slate-12"
          >{{ t('K_PROMOTORA.META.FIELDS.category') }}
          <select v-model="form.category" :disabled="editingDisabled">
            <option value="FINANCIAL_PRODUCTS_SERVICES">
              {{ t('K_PROMOTORA.META.FINANCIAL') }}
            </option>
            <option value="NONE">
              {{ t('K_PROMOTORA.META.NO_CATEGORY') }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-sm text-n-slate-12"
          >{{ t('K_PROMOTORA.META.FIELDS.apiVersion')
          }}<input
            v-model="form.apiVersion"
            :disabled="editingDisabled"
            pattern="v[0-9]+\.0"
            maxlength="8"
            required
        /></label>
        <label class="flex flex-col gap-1 text-sm text-n-slate-12"
          >{{ t('K_PROMOTORA.META.TOKEN')
          }}<input
            v-model="token"
            name="meta-token"
            type="password"
            autocomplete="new-password"
            maxlength="4096"
            :disabled="editingDisabled"
            :placeholder="
              t(
                state.connection
                  ? 'K_PROMOTORA.META.KEEP_TOKEN'
                  : 'K_PROMOTORA.META.NEW_TOKEN'
              )
            "
            :required="!state.connection"
        /></label>
        <p class="text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.META.TOKEN_HELP') }}
        </p>
        <Button
          v-if="canChangeNative('marketing:configure')"
          type="submit"
          :disabled="editingDisabled"
          :label="t('K_PROMOTORA.META.SAVE')"
        />
      </form>
      <Button
        v-if="state.connection && canChangeNative('marketing:configure')"
        :disabled="busy || Boolean(command) || pendingEdits"
        :label="t('K_PROMOTORA.META.VALIDATE')"
        @click="prepare('validate')"
      />
    </template>
    <Button
      v-if="command"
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
