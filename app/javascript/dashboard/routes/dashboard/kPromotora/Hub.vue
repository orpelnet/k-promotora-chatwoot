<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import EligibilityRules from './EligibilityRules.vue';
import PresencaIntegration from './PresencaIntegration.vue';
import HubCatalogEditor from './HubCatalogEditor.vue';
import HubRecordActions from './HubRecordActions.vue';
import HubPolicyEditor from './HubPolicyEditor.vue';

const route = useRoute();
const { t, locale } = useI18n();
const { canConfigureHub, canPublishHub, canUseNative } = useKPromotoraAccess();
const editor = ref(null);
const policy = ref(null);
const kind = ref(
  [
    'partners',
    'products',
    'accounts',
    'bindings',
    'eligibility',
    'motor',
  ].includes(route.query?.view)
    ? route.query.view
    : 'partners'
);
const records = ref([]);
const next = ref(null);
const environment = ref('');
const loading = ref(false);
const error = ref('');
const kinds = [
  'partners',
  'products',
  'accounts',
  'bindings',
  'eligibility',
  'motor',
];
let requestVersion = 0;

async function load(after = null) {
  if (kind.value === 'eligibility') {
    requestVersion += 1;
    loading.value = false;
    error.value = '';
    return;
  }
  requestVersion += 1;
  const version = requestVersion;
  loading.value = true;
  error.value = '';
  records.value = [];
  next.value = null;
  environment.value = '';
  try {
    const { data } = await api.hub(route.params.accountId, kind.value, {
      limit: 50,
      ...(after ? { after } : {}),
    });
    if (version !== requestVersion) return;
    records.value = data.records;
    next.value = data.next;
    environment.value = data.environment;
  } catch (failure) {
    if (version !== requestVersion) return;
    error.value =
      failure.response?.status === 403
        ? 'K_PROMOTORA.FORBIDDEN'
        : 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === requestVersion) loading.value = false;
  }
}

function status(row) {
  if (kind.value === 'motor') return t(`K_PROMOTORA.HUB.STATES.${row.state}`);
  const enabled = row.active ?? row.homologated ?? row.enabled;
  return t(enabled ? 'K_PROMOTORA.HUB.ENABLED' : 'K_PROMOTORA.HUB.DISABLED');
}

function edit(record = null, mode = 'create') {
  editor.value = { record, mode, key: crypto.randomUUID() };
}

function openPolicy(row, mode) {
  policy.value = {
    key: crypto.randomUUID(),
    target: row.id ?? row.code,
    scope: kind.value === 'products' ? 'product' : 'binding',
    mode,
  };
}

function date(value) {
  if (!value || !Number.isFinite(Date.parse(value)))
    return t('K_PROMOTORA.NO_DATA');
  return new Intl.DateTimeFormat((locale?.value ?? 'en').replace('_', '-'), {
    dateStyle: 'short',
    timeStyle: 'short',
  }).format(new Date(value));
}

watch([() => route.params.accountId, kind], () => load(), { immediate: true });
watch([() => route.params.accountId, kind], () => {
  editor.value = null;
  policy.value = null;
});
onBeforeUnmount(() => {
  requestVersion += 1;
});
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-auto bg-n-surface-1">
    <header
      class="flex flex-wrap items-center justify-between gap-4 px-8 pt-6 pb-4"
    >
      <div>
        <h1 class="text-heading-1 text-n-slate-12">
          {{ t('K_PROMOTORA.HUB.TITLE') }}
        </h1>
        <p class="text-sm text-n-slate-11">
          {{
            t(
              canConfigureHub || canPublishHub
                ? 'K_PROMOTORA.COMMAND.ACCESS'
                : 'K_PROMOTORA.READ_ONLY'
            )
          }}
        </p>
      </div>
      <div class="flex flex-wrap items-center gap-2">
        <Button
          size="sm"
          variant="faded"
          color="slate"
          icon="i-lucide-list-checks"
          :label="t('K_PROMOTORA.ELIGIBILITY.MENU')"
          @click="kind = 'eligibility'"
        />
        <Button
          class="shrink-0"
          size="sm"
          :label="t('K_PROMOTORA.REFRESH')"
          icon="i-lucide-refresh-cw"
          :disabled="loading"
          @click="load()"
        />
        <Button
          v-if="canConfigureHub && !['motor', 'eligibility'].includes(kind)"
          class="shrink-0"
          size="sm"
          :label="t('K_PROMOTORA.COMMAND.NEW')"
          icon="i-lucide-plus"
          @click="edit()"
        />
      </div>
    </header>
    <div class="flex flex-col gap-6 px-8 pb-8">
      <div class="flex flex-wrap items-center gap-2 text-sm text-n-slate-11">
        <span>{{ t('K_PROMOTORA.HUB.ROUTING_HELP') }}</span>
        <RouterLink
          :to="{
            name: 'automation_list',
            params: { accountId: route.params.accountId },
          }"
          class="text-n-blue-11"
        >
          {{ t('K_PROMOTORA.HUB.OPEN_AUTOMATIONS') }}
        </RouterLink>
      </div>
      <PresencaIntegration
        v-if="kind === 'partners' && canUseNative('integrations:read')"
        :account-id="String(route.params.accountId)"
      />
      <HubPolicyEditor
        v-if="policy"
        :key="policy.key"
        :account-id="String(route.params.accountId)"
        :target="policy.target"
        :scope="policy.scope"
        :mode="policy.mode"
        @close="policy = null"
      />
      <HubCatalogEditor
        v-if="editor"
        :key="editor.key"
        :account-id="String(route.params.accountId)"
        :collection="kind"
        :record="editor.record"
        :mode="editor.mode"
        @close="editor = null"
      />
      <div class="flex flex-wrap items-center gap-3">
        <label for="kp-hub-kind" class="text-sm text-n-slate-11">{{
          t('K_PROMOTORA.HUB.COLLECTION')
        }}</label>
        <Select
          id="kp-hub-kind"
          v-model="kind"
          :aria-label="t('K_PROMOTORA.HUB.COLLECTION')"
          :options="
            kinds.map(value => ({
              value,
              label: t(`K_PROMOTORA.HUB.COLLECTIONS.${value}`),
            }))
          "
        />
      </div>
      <EligibilityRules
        v-if="kind === 'eligibility'"
        :account-id="String(route.params.accountId)"
      />
      <Spinner v-else-if="loading" />
      <p v-else-if="error" role="alert" class="text-n-ruby-11">
        {{ t(error) }}
      </p>
      <template v-else>
        <p class="text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.ENVIRONMENT') }}: {{ environment }}
        </p>
        <div class="grid gap-3 md:hidden">
          <article
            v-for="row in records"
            :key="row.id ?? row.code"
            class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
          >
            <h2 class="font-medium text-n-slate-12 break-all">
              {{ row.name ?? row.id }}
            </h2>
            <HubRecordActions
              v-if="kind !== 'motor'"
              :record="row"
              :collection="kind"
              :can-configure="canConfigureHub"
              :can-publish="canPublishHub"
              @rules="openPolicy(row, 'rules')"
              @route="openPolicy(row, 'route')"
              @edit="edit(row, 'update')"
              @toggle="edit(row, kind === 'accounts' ? 'homologate' : 'enable')"
            />
            <p
              v-if="row.partner || row.product"
              class="mt-2 text-sm text-n-slate-11"
            >
              {{ [row.partner, row.product].filter(Boolean).join(' · ') }}
            </p>
            <p class="mt-2 text-sm text-n-slate-12">{{ status(row) }}</p>
            <p v-if="row.stale" class="mt-2 text-sm text-n-amber-11">
              {{ t('K_PROMOTORA.HUB.STALE') }}
            </p>
            <ol
              v-if="row.attempts?.length"
              class="mt-3 list-none space-y-3 text-sm text-n-slate-12"
            >
              <li v-for="attempt in row.attempts" :key="attempt.binding">
                <p>
                  {{ attempt.ordinal }}. {{ attempt.partner }} ·
                  {{ t(`K_PROMOTORA.HUB.STATES.${attempt.state}`) }}
                </p>
                <time v-if="attempt.evidenceAt" class="text-n-slate-11">{{
                  date(attempt.evidenceAt)
                }}</time>
              </li>
            </ol>
            <p class="mt-3 text-sm text-n-slate-11">
              {{ t('K_PROMOTORA.HUB.UPDATED_AT') }}:
              <time>{{ date(row.updated_at) }}</time>
            </p>
          </article>
          <p v-if="!records.length" class="text-sm text-n-slate-11">
            {{ t('K_PROMOTORA.EMPTY') }}
          </p>
        </div>
        <div
          class="hidden md:block overflow-x-auto rounded-xl border border-n-weak"
        >
          <table class="w-full text-sm text-start">
            <thead class="bg-n-solid-2 text-n-slate-11">
              <tr>
                <th class="p-4 text-start">{{ t('K_PROMOTORA.HUB.NAME') }}</th>
                <th class="p-4 text-start">
                  {{ t('K_PROMOTORA.HUB.PARTNER_PRODUCT') }}
                </th>
                <th class="p-4 text-start">{{ t('K_PROMOTORA.STATE') }}</th>
                <th class="p-4 text-start">
                  {{ t('K_PROMOTORA.HUB.UPDATED_AT') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in records"
                :key="row.id ?? row.code"
                class="border-t border-n-weak text-n-slate-12"
              >
                <td class="p-4 break-all">
                  {{ row.name ?? row.id }}
                  <HubRecordActions
                    v-if="kind !== 'motor'"
                    :record="row"
                    :collection="kind"
                    :can-configure="canConfigureHub"
                    :can-publish="canPublishHub"
                    @rules="openPolicy(row, 'rules')"
                    @route="openPolicy(row, 'route')"
                    @edit="edit(row, 'update')"
                    @toggle="
                      edit(row, kind === 'accounts' ? 'homologate' : 'enable')
                    "
                  />
                </td>
                <td class="p-4">
                  {{
                    [row.partner, row.product].filter(Boolean).join(' · ') ||
                    '—'
                  }}
                </td>
                <td class="p-4">
                  {{ status(row) }}
                  <span v-if="row.stale" class="text-n-amber-11">
                    · {{ t('K_PROMOTORA.HUB.STALE') }}</span
                  >
                  <ol
                    v-if="row.attempts?.length"
                    class="mt-2 list-none space-y-2"
                  >
                    <li v-for="attempt in row.attempts" :key="attempt.binding">
                      {{ attempt.ordinal }}. {{ attempt.partner }} ·
                      {{ t(`K_PROMOTORA.HUB.STATES.${attempt.state}`) }}
                      <time
                        v-if="attempt.evidenceAt"
                        class="block text-n-slate-11"
                        >{{ date(attempt.evidenceAt) }}</time
                      >
                    </li>
                  </ol>
                </td>
                <td class="p-4">
                  <time>{{ date(row.updated_at) }}</time>
                </td>
              </tr>
              <tr v-if="!records.length">
                <td colspan="4" class="p-4 text-n-slate-11">
                  {{ t('K_PROMOTORA.EMPTY') }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
        <Button
          v-if="next"
          class="shrink-0"
          size="sm"
          :label="t('K_PROMOTORA.HUB.NEXT')"
          :disabled="loading"
          @click="load(next)"
        />
      </template>
    </div>
  </section>
</template>
