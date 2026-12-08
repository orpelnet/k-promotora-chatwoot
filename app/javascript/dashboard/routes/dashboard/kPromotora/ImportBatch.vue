<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Input from 'dashboard/components-next/input/Input.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';

const props = defineProps({
  accountId: { type: String, required: true },
  batch: { type: Object, required: true },
  canConfirm: { type: Boolean, default: false },
});
const { t } = useI18n();
const reason = ref('');
const command = ref(null);
const counts = ['new', 'changed', 'unchanged', 'absent'];
watch(
  () => props.batch,
  () => {
    command.value = null;
    reason.value = '';
  }
);
function review() {
  if (!reason.value.trim()) return;
  command.value = {
    id: crypto.randomUUID(),
    action: 'imports.confirm',
    target: props.batch.id,
    baseRevision: 0,
    reason: reason.value.trim(),
    payload: {
      baseBatchId: props.batch.baseBatchId,
      reviewDigest: props.batch.reviewDigest,
    },
  };
}
</script>

<template>
  <section class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <h2 class="text-lg font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.IMPORTS.PREVIEW') }}
    </h2>
    <p class="text-sm text-n-slate-11">
      {{ batch.id }} · {{ t(`K_PROMOTORA.IMPORTS.STATUS.${batch.status}`) }}
    </p>
    <p class="text-sm text-n-slate-12">
      {{
        t('K_PROMOTORA.IMPORTS.EXPORTED', {
          date: batch.exported_at,
          count: batch.row_count,
        })
      }}
    </p>
    <dl class="grid grid-cols-2 gap-3 md:grid-cols-4">
      <div v-for="key in counts" :key="key" class="text-sm text-n-slate-12">
        <dt>{{ t(`K_PROMOTORA.IMPORTS.COUNTS.${key}`) }}</dt>
        <dd class="font-semibold">{{ batch.comparison[key] }}</dd>
      </div>
    </dl>
    <p class="text-sm text-n-slate-11">
      {{
        t('K_PROMOTORA.IMPORTS.PENDING', {
          pending: batch.summary.dataPending,
          excluded: batch.summary.excludedWithoutPhone,
        })
      }}
    </p>
    <ul
      v-if="batch.summary.issues.length"
      class="list-disc ps-5 text-sm text-n-slate-11"
    >
      <li
        v-for="issue in batch.summary.issues"
        :key="`${issue.row}:${issue.code}`"
      >
        {{
          t('K_PROMOTORA.IMPORTS.ISSUE', { row: issue.row, code: issue.code })
        }}
      </li>
    </ul>
    <p v-if="batch.summary.issuesTruncated" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.IMPORTS.TRUNCATED') }}
    </p>
    <p v-if="batch.stale" role="alert" class="text-sm text-n-ruby-11">
      {{ t('K_PROMOTORA.IMPORTS.STALE') }}
    </p>
    <p
      v-if="batch.status === 'confirmed'"
      role="status"
      class="text-sm text-n-slate-11"
    >
      {{ t('K_PROMOTORA.IMPORTS.CONFIRMED') }}
    </p>
    <form
      v-if="
        canConfirm && batch.status === 'preview' && !batch.stale && !command
      "
      class="flex flex-col gap-3"
      @submit.prevent="review"
    >
      <Input
        v-model="reason"
        autocomplete="off"
        required
        maxlength="500"
        :label="t('K_PROMOTORA.COMMAND.REASON')"
      />
      <Button
        class="self-start shrink-0"
        size="sm"
        type="submit"
        :label="t('K_PROMOTORA.IMPORTS.REVIEW_CONFIRM')"
        :disabled="!reason.trim()"
      />
    </form>
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="accountId"
      :command="command"
      return-route="k_promotora_imports"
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
