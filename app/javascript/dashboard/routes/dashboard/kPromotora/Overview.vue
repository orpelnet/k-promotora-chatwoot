<script setup>
import { ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Select from 'dashboard/components-next/select/Select.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

const route = useRoute();
const { t } = useI18n();
const report = ref(null);
const days = ref('7');
const loading = ref(false);
const error = ref('');
let requestVersion = 0;

async function load() {
  requestVersion += 1;
  const version = requestVersion;
  report.value = null;
  error.value = '';
  loading.value = true;
  try {
    const { data } = await api.overview(route.params.accountId, {
      days: days.value,
      mode: 'real',
    });
    if (version === requestVersion) report.value = data;
  } catch (failure) {
    if (version === requestVersion) {
      error.value =
        failure.response?.status === 403
          ? 'K_PROMOTORA.FORBIDDEN'
          : 'K_PROMOTORA.UNAVAILABLE';
    }
  } finally {
    if (version === requestVersion) loading.value = false;
  }
}

watch([() => route.params.accountId, days], load, { immediate: true });
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-auto bg-n-surface-1">
    <header
      class="flex flex-wrap items-center justify-between gap-4 px-8 py-6 border-b border-n-weak"
    >
      <div>
        <h1 class="text-heading-1 text-n-slate-12">
          {{ t('K_PROMOTORA.TITLE') }}
        </h1>
        <p class="text-sm text-n-slate-11">{{ t('K_PROMOTORA.READ_ONLY') }}</p>
      </div>
      <div class="flex items-center gap-3">
        <label class="text-sm text-n-slate-11" for="kp-period">{{
          t('K_PROMOTORA.PERIOD')
        }}</label>
        <Select
          id="kp-period"
          v-model="days"
          :aria-label="t('K_PROMOTORA.PERIOD')"
          :options="
            ['7', '30', '90'].map(value => ({
              value,
              label: t('K_PROMOTORA.DAYS', { days: value }),
            }))
          "
        />
        <Button
          size="sm"
          :label="t('K_PROMOTORA.REFRESH')"
          icon="i-lucide-refresh-cw"
          :disabled="loading"
          @click="load"
        />
      </div>
    </header>
    <div class="flex flex-col gap-6 p-8">
      <Spinner v-if="loading" />
      <p v-else-if="error" role="alert" class="text-n-ruby-11">
        {{ t(error) }}
      </p>
      <template v-else-if="report">
        <p
          v-if="!report.configured || report.demo"
          class="text-sm text-n-amber-11"
        >
          {{ t('K_PROMOTORA.NOT_CONFIGURED') }}
        </p>
        <p class="text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.ENVIRONMENT') }}: {{ report.environment }}
        </p>
        <h2 class="text-sm font-medium text-n-slate-12">
          {{ t('K_PROMOTORA.CLT_WORKER') }}
        </h2>
        <div class="grid grid-cols-1 gap-4 md:grid-cols-3">
          <div
            v-for="metric in ['created', 'paid', 'cancelled']"
            :key="metric"
            class="rounded-xl border border-n-weak bg-n-solid-1 p-5"
          >
            <p class="text-sm text-n-slate-11">
              {{ t(`K_PROMOTORA.METRICS.${metric}`) }}
            </p>
            <p class="text-2xl font-semibold text-n-slate-12">
              {{ report.production?.[metric] ?? t('K_PROMOTORA.NO_DATA') }}
            </p>
          </div>
        </div>
        <div class="overflow-x-auto rounded-xl border border-n-weak">
          <table class="w-full text-sm text-start">
            <thead class="bg-n-solid-2 text-n-slate-11">
              <tr>
                <th class="p-4 text-start">{{ t('K_PROMOTORA.PRODUCT') }}</th>
                <th class="p-4 text-start">{{ t('K_PROMOTORA.STATE') }}</th>
                <th class="p-4 text-start">{{ t('K_PROMOTORA.COUNT') }}</th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in report.productHealth"
                :key="`${row.product}-${row.state}`"
                class="border-t border-n-weak text-n-slate-12"
              >
                <td class="p-4">{{ row.product.toUpperCase() }}</td>
                <td class="p-4">{{ row.state }}</td>
                <td class="p-4">{{ row.count }}</td>
              </tr>
              <tr v-if="!report.productHealth.length">
                <td colspan="3" class="p-4 text-n-slate-11">
                  {{ t('K_PROMOTORA.EMPTY') }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </template>
    </div>
  </section>
</template>
