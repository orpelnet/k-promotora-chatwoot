<script setup>
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';

defineProps({ launches: { type: Array, default: () => [] }, busy: Boolean });
defineEmits(['open']);
const { t } = useI18n();
const prefix = 'K_PROMOTORA.MARKETING.LAUNCHES';
const states = [
  'blocked',
  'pending',
  'generating',
  'review',
  'unknown',
  'failed',
  'inactive',
];
const issues = {
  MARKETING_PRODUCT_INACTIVE: 'INACTIVE',
  MARKETING_HUB_RULES_PENDING: 'RULES',
  MARKETING_PRODUCT_ADAPTER_PENDING: 'PRODUCT',
  MARKETING_COMMERCIAL_ACCOUNT_PENDING: 'ACCOUNT',
  MARKETING_AI_UNAVAILABLE: 'CONNECTION',
  MARKETING_AI_SOURCE_PENDING: 'SOURCE',
  MARKETING_CAMPAIGN_LOCKED: 'LOCKED',
  MARKETING_BUSY: 'LOCKED',
  MARKETING_AI_QUOTA: 'QUOTA',
  MARKETING_AI_RECONCILIATION_REQUIRED: 'RECONCILE',
};
</script>

<template>
  <section
    v-if="launches.length"
    class="flex flex-col gap-3 rounded-xl border border-n-weak p-4"
  >
    <h2 class="text-base font-medium text-n-slate-12">
      {{ t(`${prefix}.TITLE`) }}
    </h2>
    <p class="text-sm text-n-slate-11">{{ t(`${prefix}.HELP`) }}</p>
    <article
      v-for="launch in launches"
      :key="launch.product"
      class="flex flex-wrap items-start justify-between gap-3 border-t border-n-weak pt-3"
    >
      <div class="min-w-0 flex-1 text-sm">
        <p class="break-words font-medium text-n-slate-12">
          {{ launch.product.toUpperCase() }} ·
          {{
            t(
              `${prefix}.STATES.${states.includes(launch.status) ? launch.status : 'blocked'}`
            )
          }}
        </p>
        <ul v-if="launch.issues?.length" class="m-0 pl-4 text-n-slate-11">
          <li v-for="(issue, index) in launch.issues" :key="index">
            {{
              issues[issue]
                ? t(`${prefix}.ISSUES.${issues[issue]}`)
                : t(`${prefix}.ISSUES.REVIEW`)
            }}
          </li>
        </ul>
      </div>
      <Button
        v-if="launch.campaign_id"
        :label="t(`${prefix}.OPEN`)"
        :disabled="busy"
        @click="$emit('open', launch.campaign_id)"
      />
    </article>
  </section>
</template>
