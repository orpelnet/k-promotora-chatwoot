<script setup>
import MarketingNavigation from './MarketingNavigation.vue';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import ProposalPivot from './ProposalPivot.vue';
import WorkspaceEditor from './WorkspaceEditor.vue';
import MetaCampaign from './MetaCampaign.vue';
import MarketingLaunches from './MarketingLaunches.vue';
import MarketingDraft from './MarketingDraft.vue';
import MarketingCreatives from './MarketingCreatives.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import HubCommandSubmission from './HubCommandSubmission.vue';

const route = useRoute();
const { canChangeNative } = useKPromotoraAccess();
const { t } = useI18n();
const resource = computed(() => route.params.resource);
const productChoices = computed(() =>
  resource.value === 'marketing'
    ? ['clt', 'inss', 'siape']
    : ['clt', 'inss', 'siape', 'fgts']
);
const state = ref(null);
const detail = ref(null);
const marketingDirty = ref(false);
const command = ref(null);
const query = ref('');
const product = ref('');
const busy = ref(false);
const error = ref('');
let requestVersion = 0;
const records = computed(
  () =>
    state.value?.leads ??
    state.value?.cases ??
    state.value?.proposals ??
    state.value?.campaigns ??
    state.value?.adapters ??
    []
);
function failureKey(failure) {
  if (failure.response?.status === 403) return 'K_PROMOTORA.FORBIDDEN';
  if ([409, 422].includes(failure.response?.status))
    return 'K_PROMOTORA.WORKSPACE.CHANGED';
  return 'K_PROMOTORA.UNAVAILABLE';
}
async function open(id) {
  requestVersion += 1;
  const version = requestVersion;
  busy.value = true;
  error.value = '';
  detail.value = null;
  command.value = null;
  try {
    const { data } = await api.workspace(
      route.params.accountId,
      resource.value,
      id
    );
    if (version === requestVersion) detail.value = data;
  } catch (failure) {
    if (version === requestVersion) error.value = failureKey(failure);
  } finally {
    if (version === requestVersion) busy.value = false;
  }
}
async function load(after = null) {
  requestVersion += 1;
  const version = requestVersion;
  busy.value = true;
  error.value = '';
  detail.value = null;
  command.value = null;
  state.value = null;
  try {
    const { data } = ['leads', 'proposals', 'marketing'].includes(
      resource.value
    )
      ? await api.searchWorkspace(route.params.accountId, resource.value, {
          ...(after ? { after } : {}),
          ...(resource.value !== 'proposals'
            ? {
                query: query.value,
                ...(resource.value === 'marketing'
                  ? { product: product.value }
                  : {}),
              }
            : { status: query.value, product: product.value }),
        })
      : await api.workspace(route.params.accountId, resource.value);
    if (version !== requestVersion) return;
    state.value = data;
    if (resource.value === 'operations') detail.value = data;
    let target = null;
    if (resource.value === 'marketing') target = route.query?.campaign;
    if (resource.value === 'proposals') target = route.query?.proposal;
    if (typeof target === 'string' && /^[a-f0-9-]{36}$/i.test(target))
      await open(target);
  } catch (failure) {
    if (version === requestVersion) error.value = failureKey(failure);
  } finally {
    if (version === requestVersion) busy.value = false;
  }
}
async function prepare(input) {
  if (busy.value) return;
  requestVersion += 1;
  const version = requestVersion;
  busy.value = true;
  error.value = '';
  try {
    const { data } = await api.prepareWorkspace(route.params.accountId, {
      id: crypto.randomUUID(),
      ...input,
    });
    if (version === requestVersion) command.value = data.command;
  } catch (failure) {
    if (version === requestVersion) error.value = failureKey(failure);
  } finally {
    if (version === requestVersion) busy.value = false;
  }
}
function newMarketingDraft() {
  detail.value = {
    id: crypto.randomUUID(),
    version: 0,
    editable: true,
    brief: {
      product: 'clt',
      name: '',
      format: 'FEED',
      source: { active: false, facts: [] },
      claims: [],
      disclaimers: [],
    },
  };
}
watch(
  [
    () => route.params.accountId,
    resource,
    () => route.query?.proposal,
    () => route.query?.campaign,
  ],
  () => {
    query.value = '';
    product.value = '';
    load();
  },
  { immediate: true }
);
onBeforeUnmount(() => {
  requestVersion += 1;
  detail.value = null;
  command.value = null;
});
</script>

<template>
  <section
    class="flex h-full min-w-0 w-full flex-1 flex-col gap-5 overflow-y-auto bg-n-surface-1 p-6 lg:p-8"
  >
    <MarketingNavigation v-if="resource === 'marketing'" />
    <div class="flex flex-wrap items-center justify-between gap-3">
      <h1 class="text-heading-1 text-n-slate-12">
        {{ t(`K_PROMOTORA.WORKSPACE.TITLES.${resource}`) }}
      </h1>
      <Button
        class="shrink-0"
        size="sm"
        :disabled="busy"
        :label="t('K_PROMOTORA.REFRESH')"
        @click="load()"
      />
    </div>
    <p class="text-sm text-n-slate-11">
      {{
        t(
          resource === 'marketing'
            ? 'K_PROMOTORA.MARKETING.WORKSPACE_HELP'
            : 'K_PROMOTORA.WORKSPACE.HELP'
        )
      }}
    </p>
    <form
      v-if="['leads', 'proposals', 'marketing'].includes(resource)"
      class="flex flex-wrap items-end gap-3"
      @submit.prevent="load()"
    >
      <Input
        id="native-search"
        v-model="query"
        class="w-full sm:max-w-sm"
        type="search"
        autocomplete="off"
        maxlength="100"
        :label="
          t(
            resource !== 'proposals'
              ? 'K_PROMOTORA.WORKSPACE.SEARCH'
              : 'K_PROMOTORA.WORKSPACE.STATUS_FILTER'
          )
        "
        :disabled="busy"
      />
      <Select
        v-if="['proposals', 'marketing'].includes(resource)"
        v-model="product"
        :aria-label="t('K_PROMOTORA.PRODUCT')"
        :options="[
          { value: '', label: t('K_PROMOTORA.WORKSPACE.ALL_PRODUCTS') },
          ...productChoices.map(value => ({
            value,
            label: value.toUpperCase(),
          })),
        ]"
        :disabled="busy"
      />
      <Button
        class="self-end shrink-0"
        size="sm"
        type="submit"
        :disabled="busy"
        :label="t('K_PROMOTORA.WORKSPACE.SEARCH')"
      />
    </form>
    <p v-if="busy" role="status" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.IMPORTS.LOADING') }}
    </p>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <MarketingLaunches
      v-if="resource === 'marketing' && state?.enabled !== false"
      :launches="state?.launches ?? []"
      :busy="busy"
      @open="open"
    />
    <template v-if="state && resource !== 'operations'">
      <p v-if="state.enabled === false" class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.WORKSPACE.DISABLED') }}
      </p>
      <p v-else-if="!records.length" class="text-sm text-n-slate-11">
        {{
          t(
            state.next
              ? 'K_PROMOTORA.WORKSPACE.MORE_SEARCH'
              : resource === 'marketing'
                ? 'K_PROMOTORA.MARKETING.EMPTY'
                : 'K_PROMOTORA.EMPTY'
          )
        }}
      </p>
      <ProposalPivot
        v-if="resource === 'proposals' && records.length"
        :proposals="records"
        :busy="busy"
        @open="open"
      />
      <div
        v-else-if="records.length"
        class="overflow-x-auto rounded-xl border border-n-weak"
      >
        <table class="w-full text-sm text-n-slate-12">
          <thead>
            <tr>
              <th class="p-3 text-start">
                {{ t('K_PROMOTORA.WORKSPACE.RECORD') }}
              </th>
              <th class="p-3 text-start">{{ t('K_PROMOTORA.STATE') }}</th>
              <th class="p-3 text-start">
                {{ t('K_PROMOTORA.WORKSPACE.ACTION') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in records"
              :key="row.id ?? row.code"
              class="border-t border-n-weak"
            >
              <td class="p-3">
                <p>{{ row.name ?? row.remote_id ?? row.code }}</p>
                <p class="text-n-slate-11">
                  {{ row.partner ?? row.product ?? row.phone }}
                </p>
              </td>
              <td class="p-3">
                {{
                  t(
                    `K_PROMOTORA.HUB.STATES.${row.state ?? row.status ?? row.availability}`
                  )
                }}
              </td>
              <td class="p-3">
                <Button
                  v-if="resource !== 'adapters' || row.kind === 'account'"
                  class="self-start shrink-0"
                  size="sm"
                  :disabled="busy"
                  :label="t('K_PROMOTORA.WORKSPACE.OPEN')"
                  @click="open(row.id)"
                />
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <Button
        v-if="state.next"
        class="self-start shrink-0"
        size="sm"
        :disabled="busy"
        :label="t('K_PROMOTORA.HUB.NEXT')"
        @click="load(state.next)"
      />
    </template>
    <template v-if="resource === 'operations' && state">
      <p class="text-sm text-n-slate-11">
        {{
          t(
            state.fresh
              ? 'K_PROMOTORA.WORKSPACE.FRESH'
              : 'K_PROMOTORA.WORKSPACE.STALE'
          )
        }}
      </p>
      <ul class="text-sm text-n-slate-12">
        <li v-for="(service, name) in state.services" :key="name">
          {{ name }} · {{ service.state }}
        </li>
      </ul>
      <ul class="text-sm text-n-slate-12">
        <li v-for="pause in state.pauses" :key="pause.scope">
          {{ pause.scope }} · {{ pause.reason }} · {{ pause.blocked_until }}
        </li>
      </ul>
      <ul class="text-sm text-n-slate-11">
        <li v-for="item in state.history" :key="item.id">
          {{ item.action }} · {{ item.target }} · {{ item.status }}
        </li>
      </ul>
    </template>
    <Button
      v-if="
        resource === 'marketing' &&
        state?.enabled &&
        canChangeNative('marketing:edit')
      "
      class="self-start shrink-0"
      size="sm"
      :disabled="busy || Boolean(command)"
      :label="t('K_PROMOTORA.MARKETING.NEW')"
      @click="newMarketingDraft"
    />
    <MarketingDraft
      v-if="resource === 'marketing' && detail"
      :key="`${detail.id}:${detail.version}`"
      :detail="detail"
      :disabled="busy || Boolean(command)"
      @review="prepare"
      @dirty="marketingDirty = $event"
    />
    <section
      v-if="resource === 'marketing' && detail?.planning?.strategy"
      class="rounded-xl border border-n-weak p-4"
    >
      <h2 class="text-base font-medium text-n-slate-12">
        {{ t('K_PROMOTORA.MARKETING.LAUNCHES.STRATEGY') }}
      </h2>
      <p class="whitespace-pre-wrap break-words text-sm text-n-slate-11">
        {{ detail.planning.strategy }}
      </p>
    </section>
    <MetaCampaign
      v-if="resource === 'marketing' && detail"
      :detail="detail"
      :busy="busy"
      :dirty="marketingDirty"
      @invalidate="command = null"
      @review="prepare"
    />
    <MarketingCreatives
      v-if="resource === 'marketing' && detail?.version > 0"
      :key="`creatives:${detail.id}:${detail.version}`"
      :account-id="String(route.params.accountId)"
      :detail="detail"
      :dirty="marketingDirty"
      :disabled="busy || Boolean(command)"
      @review="prepare"
    />
    <RouterLink
      v-if="resource === 'proposals' && detail?.conversation_id"
      :to="{
        name: 'inbox_conversation',
        params: {
          accountId: route.params.accountId,
          conversation_id: detail.conversation_id,
        },
      }"
      class="self-start text-sm text-n-blue-11"
    >
      {{ t('K_PROMOTORA.PIVOT.OPEN_CONVERSATION') }}
    </RouterLink>
    <WorkspaceEditor
      v-if="detail && resource !== 'marketing'"
      :key="`${resource}:${detail.id ?? detail.revision}`"
      :resource="resource"
      :detail="detail"
      :disabled="busy || Boolean(command)"
      @review="prepare"
    />
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="String(route.params.accountId)"
      :command="command"
      return-route="k_promotora_workspace"
      :return-resource="resource"
    />
    <Button
      v-if="command"
      class="self-start shrink-0"
      size="sm"
      :label="t('K_PROMOTORA.IMPORTS.CANCEL_REVIEW')"
      @click="command = null"
    />
  </section>
</template>
