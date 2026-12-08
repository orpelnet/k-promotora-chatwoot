<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import Banner from 'dashboard/components-next/banner/Banner.vue';
const props = defineProps({ accountId: { type: String, required: true } });
const { t, te } = useI18n();
const state = ref(null);
const busy = ref(false);
const error = ref('');
let version = 0;
async function load() {
  version += 1;
  const current = version;
  busy.value = true;
  state.value = null;
  error.value = '';
  try {
    const { data } = await api.workspace(props.accountId, 'eligibility');
    if (current === version) state.value = data;
  } catch {
    if (current === version) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (current === version) busy.value = false;
  }
}
function fieldLabel(field) {
  const key = `K_PROMOTORA.COMMAND.FACTS.${field.replaceAll('.', '_')}`;
  return te(key) ? t(key) : field;
}
function valueLabel(rule) {
  if (rule.operator === 'ageRange') return `${rule.min}–${rule.max}`;
  if (rule.operator === 'isNull') return t('K_PROMOTORA.NO_DATA');
  if (typeof rule.value === 'boolean')
    return t(rule.value ? 'K_PROMOTORA.COMMAND.YES' : 'K_PROMOTORA.COMMAND.NO');
  return Array.isArray(rule.value)
    ? rule.value.join(', ')
    : String(rule.value ?? '');
}
watch(() => props.accountId, load, { immediate: true });
onBeforeUnmount(() => {
  version += 1;
});
</script>

<template>
  <section class="flex flex-col gap-5">
    <div class="flex flex-wrap items-start justify-between gap-3">
      <div class="flex flex-col gap-2">
        <h2 class="text-heading-2 text-n-slate-12">
          {{ t('K_PROMOTORA.ELIGIBILITY.TITLE') }}
        </h2>
        <p class="mb-0 text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.ELIGIBILITY.HELP') }}
        </p>
      </div>
      <Button
        size="sm"
        variant="faded"
        color="slate"
        :label="t('K_PROMOTORA.REFRESH')"
        :disabled="busy"
        @click="load"
      />
    </div>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <p v-if="busy" role="status" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.COMMAND.LOADING') }}
    </p>
    <template v-if="state">
      <Banner>
        {{
          t('K_PROMOTORA.ELIGIBILITY.REUSED', {
            version: state.version,
            count: state.rules.length,
          })
        }}
      </Banner>
      <div class="overflow-x-auto rounded-xl border border-n-weak">
        <table class="w-full text-sm text-n-slate-12">
          <thead>
            <tr>
              <th class="p-3 text-start">
                {{ t('K_PROMOTORA.ELIGIBILITY.RULE') }}
              </th>
              <th class="p-3 text-start">
                {{ t('K_PROMOTORA.COMMAND.FACT') }}
              </th>
              <th class="p-3 text-start">
                {{ t('K_PROMOTORA.COMMAND.CONDITION') }}
              </th>
              <th class="p-3 text-start">
                {{ t('K_PROMOTORA.COMMAND.VALUE') }}
              </th>
              <th class="p-3 text-start">{{ t('K_PROMOTORA.STATE') }}</th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="rule in state.rules"
              :key="rule.id"
              class="border-t border-n-weak"
            >
              <td class="p-3">
                <p class="mb-1 font-medium">{{ rule.name }}</p>
                <span class="text-xs text-n-slate-11">{{ rule.id }}</span>
              </td>
              <td class="p-3">{{ fieldLabel(rule.field) }}</td>
              <td class="p-3">
                {{ t(`K_PROMOTORA.COMMAND.OPERATORS.${rule.operator}`) }}
              </td>
              <td class="max-w-lg break-words p-3">{{ valueLabel(rule) }}</td>
              <td class="p-3">
                {{
                  t(
                    rule.enabled
                      ? 'K_PROMOTORA.HUB.ENABLED'
                      : 'K_PROMOTORA.HUB.DISABLED'
                  )
                }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <p class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.ELIGIBILITY.SUPPLEMENTAL') }}
      </p>
    </template>
  </section>
</template>
