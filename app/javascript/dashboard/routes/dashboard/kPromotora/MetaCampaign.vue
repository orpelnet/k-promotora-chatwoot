<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import Button from 'dashboard/components-next/button/Button.vue';
const props = defineProps({
  detail: { type: Object, required: true },
  busy: Boolean,
  dirty: Boolean,
});
const emit = defineEmits(['review', 'invalidate']);
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const binding = ref('');
const reason = ref('');
const commercial = ref(false);
const budget = ref(false);
const previewReviewed = ref(false);
const original = ref('');
const remote = ref({ campaign: '', adset: '', creative: '', ad: '' });
const ids = ['campaign', 'adset', 'creative', 'ad'];
watch(
  [binding, reason, commercial, budget, previewReviewed, original, remote],
  () => emit('invalidate'),
  { deep: true }
);
const failed = computed(
  () =>
    props.detail.meta?.commands?.filter(
      c =>
        ['unknown', 'failed'].includes(c.state) &&
        ['create', 'activate', 'pause'].includes(c.action)
    ) ?? []
);
const allowed = computed(
  () => !props.busy && !props.dirty && reason.value.trim().length >= 10
);
const preview = computed(() => props.detail.meta?.observation);
function can(kind) {
  const capability = {
    bind: 'marketing:edit',
    create: 'marketing:publish',
    activate: 'marketing:activate',
    pause: 'marketing:pause',
    preview: 'marketing:reconcile',
    reconcile: 'marketing:reconcile',
  }[kind];
  if (!allowed.value || !canChangeNative(capability)) return false;
  const d = props.detail;
  const m = d.meta;
  if (kind === 'bind')
    return (
      d.delivery === 'NOT_CREATED' &&
      !d.remote.campaign &&
      binding.value &&
      commercial.value
    );
  if (['create', 'activate', 'pause'].includes(kind) && !m.writes) return false;
  if (kind !== 'bind' && !d.approval?.packageHash) return false;
  if (
    ['create', 'activate'].includes(kind) &&
    (!m.connection?.verified || !d.approval?.matchesApproval)
  )
    return false;
  if (kind === 'create')
    return (
      d.review === 'APPROVED' &&
      d.approval?.matchesApproval &&
      ['NOT_CREATED', 'PARTIAL_PAUSED'].includes(d.delivery) &&
      m.bindingReady
    );
  if (
    kind === 'activate' &&
    (!preview.value?.observed_at ||
      Date.now() < Date.parse(preview.value.observed_at) ||
      Date.now() - Date.parse(preview.value.observed_at) > 900000)
  )
    return false;
  if (kind === 'activate')
    return (
      m.activation &&
      d.review === 'APPROVED' &&
      ['CREATED_PAUSED', 'PAUSED'].includes(d.delivery) &&
      preview.value?.previews.length === 2 &&
      previewReviewed.value &&
      budget.value
    );
  if (kind === 'pause')
    return (
      Boolean(d.remote.campaign) &&
      !failed.value.some(c => c.state === 'unknown')
    );
  if (kind === 'preview') return ids.every(key => d.remote[key]);
  return Boolean(original.value);
}
function review(kind) {
  if (!can(kind)) return;
  const input = { version: props.detail.version };
  if (kind === 'bind')
    Object.assign(input, {
      bindingId: binding.value,
      commercialReviewed: true,
    });
  else Object.assign(input, { packageHash: props.detail.approval.packageHash });
  if (kind === 'activate')
    Object.assign(input, {
      previewId: preview.value.id,
      previewReviewed: true,
      budgetConfirmed: true,
    });
  if (kind === 'reconcile')
    Object.assign(input, {
      originalId: original.value,
      remote: Object.fromEntries(
        Object.entries(remote.value).filter(([, value]) => value)
      ),
    });
  emit('review', {
    action: `marketing.meta.${kind}`,
    target: props.detail.id,
    input,
    reason: reason.value.trim(),
  });
}
function safeURL(value) {
  try {
    const url = new URL(value);
    return url.protocol === 'https:' &&
      url.hostname === 'www.facebook.com' &&
      url.pathname === '/ads/api/preview_iframe.php'
      ? url.href
      : null;
  } catch {
    return null;
  }
}
watch(
  () => [
    props.detail.id,
    props.detail.version,
    props.detail.meta?.connection?.revision,
    props.detail.meta?.observation?.id,
  ],
  () => {
    binding.value = props.detail.meta?.binding?.binding_id ?? '';
    reason.value = '';
    commercial.value = false;
    budget.value = false;
    previewReviewed.value = false;
    original.value = '';
    remote.value = { campaign: '', adset: '', creative: '', ad: '' };
  },
  { immediate: true }
);
</script>

<template>
  <section
    v-if="detail.meta?.enabled"
    class="flex flex-col gap-3 rounded-xl border border-n-weak p-5"
  >
    <h2 class="text-base font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.META.CAMPAIGN_TITLE') }}
    </h2>
    <p v-if="!detail.meta.writes" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.META.WRITES_OFF') }}
    </p>
    <p v-if="dirty" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.META.UNSAVED') }}
    </p>
    <label class="flex flex-col gap-1 text-sm text-n-slate-12">
      <span>{{ t('K_PROMOTORA.META.REASON') }}</span>
      <input v-model="reason" maxlength="300" :disabled="busy" />
    </label>
    <template
      v-if="
        detail.delivery === 'NOT_CREATED' &&
        !detail.remote.campaign &&
        canChangeNative('marketing:edit')
      "
    >
      <label class="flex flex-col gap-1 text-sm text-n-slate-12"
        >{{ t('K_PROMOTORA.META.BINDING')
        }}<select v-model="binding" :disabled="busy || dirty">
          <option value="">{{ t('K_PROMOTORA.META.CHOOSE') }}</option>
          <option
            v-for="item in detail.meta.bindings"
            :key="item.id"
            :value="item.id"
          >
            {{ item.partner_name }} · {{ item.account_name }}
          </option>
        </select></label
      >
      <label class="text-sm text-n-slate-12"
        ><input
          v-model="commercial"
          type="checkbox"
          :disabled="busy || dirty"
        />{{ t('K_PROMOTORA.META.BINDING_REVIEW') }}</label
      >
      <Button
        :disabled="!can('bind')"
        :label="t('K_PROMOTORA.META.BIND')"
        @click="review('bind')"
      />
    </template>
    <p v-if="!detail.meta.bindingReady" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.META.BINDING_PENDING') }}
    </p>
    <div class="flex flex-wrap gap-2">
      <Button
        v-for="kind in ['create', 'preview', 'pause']"
        :key="kind"
        :disabled="!can(kind)"
        :label="t(`K_PROMOTORA.META.ACTIONS.${kind}`)"
        @click="review(kind)"
      />
    </div>
    <template v-if="preview">
      <p class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.META.OBSERVED') }}
        {{ preview.observation?.effective ?? t('K_PROMOTORA.NO_DATA') }} ·
        {{ preview.observed_at }}
      </p>
      <p class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.META.PREVIEW_HELP') }}
      </p>
      <a
        v-for="item in preview.previews"
        :key="item.format"
        :href="safeURL(item.url)"
        target="_blank"
        rel="noopener noreferrer"
        class="text-sm text-n-blue-9"
        >{{ t(`K_PROMOTORA.META.FORMATS.${item.format}`) }}</a
      >
      <label class="text-sm text-n-slate-12"
        ><input
          v-model="previewReviewed"
          type="checkbox"
          :disabled="busy || dirty"
        />{{ t('K_PROMOTORA.META.REVIEWED') }}</label
      >
      <label class="text-sm text-n-slate-12"
        ><input v-model="budget" type="checkbox" :disabled="busy || dirty" />{{
          t('K_PROMOTORA.META.BUDGET_CONFIRMED')
        }}</label
      >
      <Button
        :disabled="!can('activate')"
        :label="t('K_PROMOTORA.META.ACTIONS.activate')"
        @click="review('activate')"
      />
    </template>
    <template v-if="failed.length && canChangeNative('marketing:reconcile')">
      <p class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.META.RECONCILE_HELP') }}
      </p>
      <select
        v-model="original"
        :disabled="busy || dirty"
        :aria-label="t('K_PROMOTORA.META.FAILED_COMMAND')"
      >
        <option value="">{{ t('K_PROMOTORA.META.CHOOSE') }}</option>
        <option v-for="item in failed" :key="item.id" :value="item.id">
          {{ t(`K_PROMOTORA.META.ACTIONS.${item.action}`) }} ·
          {{ item.created_at }}
        </option>
      </select>
      <label
        v-for="key in ids"
        :key="key"
        class="flex flex-col gap-1 text-sm text-n-slate-12"
        >{{ t(`K_PROMOTORA.META.REMOTE.${key}`)
        }}<input
          v-model="remote[key]"
          :disabled="busy || dirty"
          inputmode="numeric"
          pattern="[0-9]*"
          maxlength="30"
          :placeholder="detail.remote[key] ?? ''"
      /></label>
      <Button
        :disabled="!can('reconcile')"
        :label="t('K_PROMOTORA.META.ACTIONS.reconcile')"
        @click="review('reconcile')"
      />
    </template>
    <ul class="text-sm text-n-slate-11">
      <li v-for="item in detail.meta.commands" :key="item.id">
        {{ t(`K_PROMOTORA.META.ACTIONS.${item.action}`) }} ·
        {{ t(`K_PROMOTORA.META.STATES.${item.state}`) }}
      </li>
    </ul>
  </section>
</template>
