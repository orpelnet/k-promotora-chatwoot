<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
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
      {{ t(`K_PROMOTORA.MARKETING.REVIEW_STATES.${detail.review}`) }} ·
      {{ t(`K_PROMOTORA.MARKETING.DELIVERY_STATES.${detail.delivery}`) }}
    </p>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.MARKETING.PENDING') }}
    </p>
    <form class="grid gap-4 md:grid-cols-2" @submit.prevent="review">
      <div class="flex flex-col gap-2">
        <label for="marketing-product" class="text-heading-3 text-n-slate-12">{{
          t('K_PROMOTORA.PRODUCT')
        }}</label>
        <Select
          id="marketing-product"
          v-model="brief.product"
          :disabled="!canEdit"
          :aria-label="t('K_PROMOTORA.PRODUCT')"
          :options="
            ['clt', 'inss', 'siape'].map(value => ({
              value,
              label: value.toUpperCase(),
            }))
          "
        />
      </div>
      <div class="flex flex-col gap-2">
        <label for="marketing-format" class="text-heading-3 text-n-slate-12">{{
          t('K_PROMOTORA.MARKETING.FORMAT')
        }}</label>
        <Select
          id="marketing-format"
          v-model="brief.format"
          :disabled="!canEdit"
          :aria-label="t('K_PROMOTORA.MARKETING.FORMAT')"
          :options="
            ['FEED', 'STORIES'].map(value => ({
              value,
              label: t(`K_PROMOTORA.MARKETING.${value}`),
            }))
          "
        />
      </div>
      <Input
        v-for="field in fields"
        :id="`marketing-${field}`"
        :key="field"
        v-model="brief[field]"
        :label="t(`K_PROMOTORA.MARKETING.FIELDS.${field}`)"
        maxlength="120"
        autocomplete="off"
        :disabled="!canEdit"
      />
      <TextArea
        id="marketing-copy"
        v-model="brief.copy"
        class="md:col-span-2"
        :label="t('K_PROMOTORA.MARKETING.COPY')"
        :max-length="2000"
        :disabled="!canEdit"
      />
      <Input
        v-for="field in ['start', 'end']"
        :id="`marketing-${field}`"
        :key="field"
        :model-value="localDate(brief[field])"
        type="datetime-local"
        :label="t(`K_PROMOTORA.MARKETING.FIELDS.${field}`)"
        :disabled="!canEdit"
        @update:model-value="setDate(brief, field, $event)"
      />
      <template
        v-for="field in ['reference', 'supplier', 'observedAt', 'expiresAt']"
        :key="field"
      >
        <Input
          v-if="['observedAt', 'expiresAt'].includes(field)"
          :id="`marketing-source-${field}`"
          :model-value="localDate(brief.source[field])"
          type="datetime-local"
          :label="t(`K_PROMOTORA.MARKETING.SOURCE.${field}`)"
          :disabled="!canEdit"
          @update:model-value="setDate(brief.source, field, $event)"
        />
        <Input
          v-else
          :id="`marketing-source-${field}`"
          v-model="brief.source[field]"
          maxlength="500"
          :label="t(`K_PROMOTORA.MARKETING.SOURCE.${field}`)"
          :disabled="!canEdit"
        />
      </template>
      <label
        class="flex items-center gap-2 text-sm text-n-slate-12 md:col-span-2"
      >
        <Checkbox
          id="marketing-source-active"
          v-model="brief.source.active"
          :disabled="!canEdit"
        />
        <span>{{ t('K_PROMOTORA.MARKETING.SOURCE_ACTIVE') }}</span>
      </label>
      <TextArea
        v-for="field in ['claims', 'disclaimers', 'facts']"
        :id="`marketing-${field}`"
        :key="field"
        v-model="multiline[field]"
        class="md:col-span-2"
        :label="t(`K_PROMOTORA.MARKETING.LINES.${field}`)"
        :max-length="6000"
        :disabled="!canEdit"
      />
      <Input
        id="marketing-reason"
        v-model="reason"
        class="md:col-span-2"
        :label="t('K_PROMOTORA.COMMAND.REASON')"
        minlength="10"
        maxlength="300"
        :disabled="!canEdit"
      />
      <Button
        v-if="canChangeNative('marketing:edit') && detail.editable"
        class="justify-self-start"
        size="sm"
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
