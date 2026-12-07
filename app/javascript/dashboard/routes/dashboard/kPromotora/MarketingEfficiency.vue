<script setup>
import Select from 'dashboard/components-next/select/Select.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import MarketingPage from './MarketingPage.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
const route = useRoute();
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const account = computed(() => String(route.params.accountId));
const filters = ref({
  days: 30,
  product: 'all',
  partner: 'all',
  namespace: 'all',
});
const report = ref(null);
const messages = ref([]);
const selected = ref(null);
const detail = ref(null);
const reason = ref('');
const reviewed = ref(false);
const busy = ref(false);
const error = ref('');
const command = ref(null);
const fields = [
  'conversations',
  'leads',
  'offers',
  'qualified',
  'submitted',
  'signed',
  'paid',
];
let generation = 0;
const rows = computed(() => report.value?.rows ?? []);
async function load() {
  generation += 1;
  const version = generation;
  busy.value = true;
  error.value = '';
  selected.value = null;
  detail.value = null;
  command.value = null;
  try {
    const { data } = await api.searchWorkspace(
      account.value,
      'efficiency',
      filters.value
    );
    if (version !== generation) return;
    report.value = data;
    try {
      const result = await api.messages(account.value);
      if (version === generation) messages.value = result.data.campaigns;
    } catch {
      if (version === generation) messages.value = [];
    }
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function select(row) {
  selected.value = row;
  detail.value = null;
  command.value = null;
  reviewed.value = false;
  if (row.namespace !== 'meta_ads') return;
  generation += 1;
  const version = generation;
  busy.value = true;
  try {
    const { data } = await api.workspace(account.value, 'marketing', row.id);
    if (version === generation) detail.value = data;
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function prepare(action, optimization = null, index = 0) {
  if (busy.value || !reviewed.value || reason.value.trim().length < 10) return;
  const version = generation;
  busy.value = true;
  try {
    let input;
    let target = selected.value.id;
    if (action === 'marketing.meta.sync')
      input = {
        version: detail.value.version,
        packageHash: detail.value.approval.packageHash,
      };
    else if (action === 'marketing.optimize')
      input = {
        version: selected.value.revision,
        days: report.value.filters.days,
        evidenceHash: selected.value.evidenceHash,
        reviewed: true,
      };
    else {
      target = crypto.randomUUID();
      input = {
        version: 0,
        optimizationId: optimization.id,
        suggestionIndex: index,
      };
    }
    const { data } = await api.prepareWorkspace(account.value, {
      id: crypto.randomUUID(),
      action,
      target,
      reason: reason.value,
      input,
    });
    if (version === generation) command.value = data.command;
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.WORKSPACE.CHANGED';
  } finally {
    if (version === generation) busy.value = false;
  }
}
watch(
  account,
  () => {
    report.value = null;
    messages.value = [];
    load();
  },
  { immediate: true }
);
watch(
  [filters, reason, reviewed],
  () => {
    command.value = null;
  },
  { deep: true }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <MarketingPage
    :title="t('K_PROMOTORA.EFFICIENCY.TITLE')"
    :description="t('K_PROMOTORA.EFFICIENCY.HELP')"
    :busy="busy"
    :ready="Boolean(report)"
    :error="error"
    @refresh="load"
  >
    <div class="flex flex-wrap items-end gap-4">
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.EFFICIENCY.WINDOW') }}</span>
        <Select
          v-model="filters.days"
          :aria-label="t('K_PROMOTORA.EFFICIENCY.WINDOW')"
          :options="
            [7, 30, 90].map(days => ({ value: days, label: String(days) }))
          "
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.MESSAGES.PRODUCT') }}</span>
        <Select
          v-model="filters.product"
          :aria-label="t('K_PROMOTORA.MESSAGES.PRODUCT')"
          :options="[
            { value: 'all', label: t('K_PROMOTORA.EFFICIENCY.ALL') },
            ...(report?.products ?? []).map(product => ({
              value: product.code,
              label: product.name,
            })),
          ]"
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.EFFICIENCY.PARTNER') }}</span>
        <Select
          v-model="filters.partner"
          :aria-label="t('K_PROMOTORA.EFFICIENCY.PARTNER')"
          :options="[
            { value: 'all', label: t('K_PROMOTORA.EFFICIENCY.ALL') },
            ...(report?.partners ?? []).map(partner => ({
              value: partner.code,
              label: partner.name,
            })),
          ]"
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.EFFICIENCY.CHANNEL') }}</span>
        <Select
          v-model="filters.namespace"
          :aria-label="t('K_PROMOTORA.EFFICIENCY.CHANNEL')"
          :options="
            ['all', 'meta_ads', 'chatwoot', 'core_aws'].map(namespace => ({
              value: namespace,
              label: t(`K_PROMOTORA.EFFICIENCY.NAMESPACES.${namespace}`),
            }))
          "
        />
      </div>
      <Button
        variant="faded"
        color="slate"
        :label="t('K_PROMOTORA.REFRESH')"
        :disabled="busy"
        @click="load"
      />
    </div>
    <section
      v-if="report"
      class="flex flex-col gap-2 rounded-xl border border-n-weak bg-n-solid-1 p-6 text-sm text-n-slate-11"
    >
      <p>
        {{ report.since }} · {{ report.until }} ·
        {{ t('K_PROMOTORA.EFFICIENCY.CUTOFF') }} {{ report.cutoff }}
      </p>
      <p>
        {{
          t('K_PROMOTORA.EFFICIENCY.COVERAGE', {
            total: report.coverage.total,
            attributed: report.coverage.attributed,
            unattributed: report.coverage.unattributed,
          })
        }}
      </p>
      <p v-if="!report.coverage.configured">
        {{ t('K_PROMOTORA.EFFICIENCY.SCOPE_PENDING') }}
      </p>
      <p v-if="report.limited">{{ t('K_PROMOTORA.EFFICIENCY.LIMITED') }}</p>
    </section>
    <div class="grid gap-4 md:grid-cols-2">
      <article
        v-for="row in rows"
        :key="`${row.namespace}:${row.id}`"
        class="flex min-w-0 flex-col gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-6"
      >
        <Button
          variant="ghost"
          color="slate"
          :label="row.name"
          :disabled="busy"
          @click="select(row)"
        />
        <p class="mb-0 text-sm text-n-slate-11">
          {{ t(`K_PROMOTORA.EFFICIENCY.NAMESPACES.${row.namespace}`) }} ·
          {{ row.product?.toUpperCase() }} ·
          {{ row.partner ?? t('K_PROMOTORA.NO_DATA') }}
        </p>
        <p>
          {{ t('K_PROMOTORA.EFFICIENCY.SPEND') }} ·
          {{ row.media ? `BRL ${row.media.spend}` : t('K_PROMOTORA.NO_DATA') }}
          · {{ row.observed_at ?? t('K_PROMOTORA.NO_DATA') }}
        </p>
        <p v-if="row.media">
          {{
            t('K_PROMOTORA.EFFICIENCY.MEDIA', {
              reach: row.media.reach,
              impressions: row.media.impressions,
              clicks: row.media.inline_link_clicks,
            })
          }}
        </p>
        <div class="grid grid-cols-2 gap-2 text-sm">
          <p v-for="field in fields" :key="field" class="mb-0">
            {{ t(`K_PROMOTORA.EFFICIENCY.FUNNEL.${field}`) }} · {{ row[field] }}
          </p>
        </div>
        <p>
          {{ t('K_PROMOTORA.EFFICIENCY.CREDIT') }} ·
          {{
            row.paidCredit ? `BRL ${row.paidCredit}` : t('K_PROMOTORA.NO_DATA')
          }}
        </p>
        <p class="text-sm text-n-slate-11">
          {{
            t('K_PROMOTORA.EFFICIENCY.AMOUNT_COVERAGE', {
              known: row.paidKnown,
              missing: row.paidMissing,
            })
          }}
        </p>
        <p v-if="row.rates" class="text-sm">
          {{
            t('K_PROMOTORA.EFFICIENCY.COSTS', {
              cpc: row.rates.cpc ?? t('K_PROMOTORA.NO_DATA'),
              proposal: row.rates.perSubmitted ?? t('K_PROMOTORA.NO_DATA'),
              paid: row.rates.perPaid ?? t('K_PROMOTORA.NO_DATA'),
            })
          }}
        </p>
        <p
          v-for="item in row.recommendations"
          :key="item.code"
          class="mb-0 text-sm text-n-slate-11"
        >
          {{ t(`K_PROMOTORA.EFFICIENCY.RECOMMENDATIONS.${item.code}`) }}
        </p>
      </article>
    </div>
    <details
      v-if="messages.length"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-6"
    >
      <summary class="cursor-pointer text-heading-2">
        {{ t('K_PROMOTORA.EFFICIENCY.MESSAGE_DELIVERY') }}
      </summary>
      <p class="mt-4 text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.EFFICIENCY.MESSAGE_HELP') }}
      </p>
      <div v-for="campaign in messages" :key="campaign.id" class="my-3 text-sm">
        <p>
          {{ campaign.payload.title }} ·
          {{ campaign.payload.product.toUpperCase() }}
        </p>
        <p v-for="(count, state) in campaign.counts" :key="state">
          {{ t(`K_PROMOTORA.MESSAGES.STATES.${state}`) }} · {{ count }}
        </p>
      </div>
    </details>
    <section
      v-if="selected?.namespace === 'meta_ads' && detail"
      class="flex flex-col gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-6"
    >
      <h2 class="text-heading-2">{{ selected.name }}</h2>
      <Input
        v-model="reason"
        :label="t('K_PROMOTORA.MESSAGES.REASON')"
        maxlength="500"
      />
      <label class="flex items-start gap-2">
        <Checkbox v-model="reviewed" />
        <span>{{ t('K_PROMOTORA.EFFICIENCY.REVIEWED') }}</span>
      </label>
      <div class="flex flex-wrap gap-2">
        <Button
          variant="faded"
          color="slate"
          :label="t('K_PROMOTORA.EFFICIENCY.SYNC')"
          :disabled="
            busy ||
            !reviewed ||
            !detail.approval.packageHash ||
            !canChangeNative('marketing:reconcile')
          "
          @click="prepare('marketing.meta.sync')"
        />
        <Button
          :label="t('K_PROMOTORA.EFFICIENCY.AI')"
          :disabled="
            busy ||
            !reviewed ||
            !report.optimizationEnabled ||
            !canChangeNative('marketing:edit')
          "
          @click="prepare('marketing.optimize')"
        />
      </div>
      <article
        v-for="optimization in detail.optimizations"
        :key="optimization.id"
        class="rounded-xl border border-n-weak p-4"
      >
        <p class="text-sm text-n-slate-11">
          {{ optimization.state }} · {{ optimization.created_at }}
        </p>
        <div
          v-for="(suggestion, index) in optimization.result?.suggestions"
          :key="index"
          class="my-3 flex flex-col gap-3"
        >
          <p class="whitespace-pre-wrap">{{ suggestion.analysis }}</p>
          <p>{{ suggestion.title }}</p>
          <p>{{ suggestion.copy }}</p>
          <Button
            :disabled="busy || !reviewed || !canChangeNative('marketing:edit')"
            :label="t('K_PROMOTORA.EFFICIENCY.DRAFT')"
            @click="
              prepare('marketing.optimization.draft', optimization, index)
            "
          />
        </div>
      </article>
    </section>
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="account"
      :command="command"
      return-route="k_promotora_efficiency"
    />
  </MarketingPage>
</template>
