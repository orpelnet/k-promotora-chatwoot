<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  detail: { type: Object, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['review', 'dirty']);
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const brief = reactive({});
const reason = ref('');
const multiline = reactive({ claims: '', disclaimers: '', facts: '' });
const fields = [
  'name',
  'title',
  'region',
  'regionCode',
  'destination',
  'daily',
  'total',
];
const canEdit = computed(
  () =>
    !props.disabled &&
    props.detail.editable &&
    canChangeNative('marketing:edit')
);
watch(
  () => props.detail,
  detail => {
    Object.keys(brief).forEach(key => {
      delete brief[key];
    });
    Object.assign(brief, JSON.parse(JSON.stringify(detail.brief)));
    brief.source ??= { active: false };
    reason.value = '';
    multiline.claims = (brief.claims ?? []).join('\n');
    multiline.disclaimers = (brief.disclaimers ?? []).join('\n');
    multiline.facts = (brief.source.facts ?? []).join('\n');
  },
  { immediate: true }
);
const dirty = computed(
  () =>
    JSON.stringify(brief) !== JSON.stringify(props.detail.brief) ||
    ['claims', 'disclaimers'].some(
      key => multiline[key] !== (props.detail.brief[key] ?? []).join('\n')
    ) ||
    multiline.facts !== (props.detail.brief.source?.facts ?? []).join('\n')
);
watch(dirty, value => emit('dirty', value), { immediate: true });
function localDate(value) {
  if (!value || !Number.isFinite(Date.parse(value))) return '';
  const date = new Date(value);
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000)
    .toISOString()
    .slice(0, 16);
}
function setDate(target, field, value) {
  target[field] = value ? new Date(value).toISOString() : null;
}
function review() {
  if (!canEdit.value || reason.value.trim().length < 10) return;
  const value = JSON.parse(JSON.stringify(brief));
  const lines = text =>
    text
      .split('\n')
      .map(line => line.trim())
      .filter(Boolean);
  value.claims = lines(multiline.claims);
  value.disclaimers = lines(multiline.disclaimers);
  value.source.facts = lines(multiline.facts);
  emit('review', {
    action: 'marketing.save',
    target: props.detail.id,
    input: { version: props.detail.version, brief: value },
    reason: reason.value.trim(),
  });
}
</script>

<template>
  <section class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <h2 class="text-lg font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.MARKETING.DRAFT') }}
    </h2>
    <p class="text-sm text-n-slate-11">{{ t('K_PROMOTORA.MARKETING.HELP') }}</p>
    <p v-if="detail.review || detail.delivery" class="text-sm text-n-slate-12">
      {{ detail.review }} · {{ detail.delivery }}
    </p>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.MARKETING.PENDING') }}
    </p>
    <form class="grid gap-3 md:grid-cols-2" @submit.prevent="review">
      <div class="flex flex-col gap-1">
        <label for="marketing-product">{{ t('K_PROMOTORA.PRODUCT') }}</label>
        <select
          id="marketing-product"
          v-model="brief.product"
          :disabled="!canEdit"
        >
          <option
            v-for="value in ['clt', 'inss', 'siape']"
            :key="value"
            :value="value"
          >
            {{ value.toUpperCase() }}
          </option>
        </select>
      </div>
      <div class="flex flex-col gap-1">
        <label for="marketing-format">{{
          t('K_PROMOTORA.MARKETING.FORMAT')
        }}</label>
        <select
          id="marketing-format"
          v-model="brief.format"
          :disabled="!canEdit"
        >
          <option value="FEED">{{ t('K_PROMOTORA.MARKETING.FEED') }}</option>
          <option value="STORIES">
            {{ t('K_PROMOTORA.MARKETING.STORIES') }}
          </option>
        </select>
      </div>
      <div v-for="field in fields" :key="field" class="flex flex-col gap-1">
        <label :for="`marketing-${field}`">{{
          t(`K_PROMOTORA.MARKETING.FIELDS.${field}`)
        }}</label>
        <input
          :id="`marketing-${field}`"
          v-model="brief[field]"
          type="text"
          maxlength="120"
          autocomplete="off"
          :disabled="!canEdit"
        />
      </div>
      <div class="flex flex-col gap-1 md:col-span-2">
        <label for="marketing-copy">{{
          t('K_PROMOTORA.MARKETING.COPY')
        }}</label>
        <textarea
          id="marketing-copy"
          v-model="brief.copy"
          maxlength="2000"
          rows="5"
          :disabled="!canEdit"
        />
      </div>
      <div
        v-for="field in ['start', 'end']"
        :key="field"
        class="flex flex-col gap-1"
      >
        <label :for="`marketing-${field}`">{{
          t(`K_PROMOTORA.MARKETING.FIELDS.${field}`)
        }}</label>
        <input
          :id="`marketing-${field}`"
          :value="localDate(brief[field])"
          type="datetime-local"
          :disabled="!canEdit"
          @change="setDate(brief, field, $event.target.value)"
        />
      </div>
      <div
        v-for="field in ['reference', 'supplier', 'observedAt', 'expiresAt']"
        :key="field"
        class="flex flex-col gap-1"
      >
        <label :for="`marketing-source-${field}`">{{
          t(`K_PROMOTORA.MARKETING.SOURCE.${field}`)
        }}</label>
        <input
          v-if="['observedAt', 'expiresAt'].includes(field)"
          :id="`marketing-source-${field}`"
          :value="localDate(brief.source[field])"
          type="datetime-local"
          :disabled="!canEdit"
          @change="setDate(brief.source, field, $event.target.value)"
        />
        <input
          v-else
          :id="`marketing-source-${field}`"
          v-model="brief.source[field]"
          type="text"
          maxlength="500"
          :disabled="!canEdit"
        />
      </div>
      <div class="flex items-center gap-2">
        <input
          id="marketing-source-active"
          v-model="brief.source.active"
          type="checkbox"
          :disabled="!canEdit"
        />
        <label for="marketing-source-active">{{
          t('K_PROMOTORA.MARKETING.SOURCE_ACTIVE')
        }}</label>
      </div>
      <div
        v-for="field in ['claims', 'disclaimers', 'facts']"
        :key="field"
        class="flex flex-col gap-1 md:col-span-2"
      >
        <label :for="`marketing-${field}`">{{
          t(`K_PROMOTORA.MARKETING.LINES.${field}`)
        }}</label>
        <textarea
          :id="`marketing-${field}`"
          v-model="multiline[field]"
          rows="3"
          maxlength="6000"
          :disabled="!canEdit"
        />
      </div>
      <div class="flex flex-col gap-1 md:col-span-2">
        <label for="marketing-reason">{{
          t('K_PROMOTORA.COMMAND.REASON')
        }}</label>
        <input
          id="marketing-reason"
          v-model="reason"
          type="text"
          minlength="10"
          maxlength="300"
          :disabled="!canEdit"
        />
      </div>
      <Button
        v-if="canChangeNative('marketing:edit') && detail.editable"
        type="submit"
        :disabled="!canEdit || reason.trim().length < 10"
        :label="t('K_PROMOTORA.MARKETING.REVIEW')"
      />
    </form>
    <ul class="text-sm text-n-amber-11">
      <li v-for="message in detail.blockers" :key="message">{{ message }}</li>
    </ul>
    <template v-if="detail.report">
      <h3 class="font-medium text-n-slate-12">
        {{ t('K_PROMOTORA.MARKETING.REPORT') }}
      </h3>
      <p class="text-sm text-n-slate-11">
        {{ detail.report.since }} · {{ detail.report.until }}
      </p>
      <p v-if="!detail.report.media" class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.MARKETING.NO_METRICS') }}
      </p>
      <p v-if="detail.report.media" class="text-sm text-n-slate-12">
        {{ t('K_PROMOTORA.MARKETING.SPEND') }}:
        {{ detail.report.media.spend ?? t('K_PROMOTORA.NO_DATA') }} ·
        {{ detail.report.observedAt }}
      </p>
      <dl class="grid grid-cols-2 gap-2 text-sm text-n-slate-12">
        <template v-for="(value, field) in detail.report.counts" :key="field">
          <dt>{{ t(`K_PROMOTORA.MARKETING.COUNTS.${field}`) }}</dt>
          <dd>{{ value }}</dd>
        </template>
      </dl>
    </template>
    <ul class="text-sm text-n-slate-11">
      <li
        v-for="item in detail.history"
        :key="`${item.created_at}:${item.action}`"
      >
        {{ item.action }} · {{ item.created_at }}
      </li>
    </ul>
  </section>
</template>
