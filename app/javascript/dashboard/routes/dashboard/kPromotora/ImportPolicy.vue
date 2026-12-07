<script setup>
import { reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';

const props = defineProps({
  accountId: { type: String, required: true },
  sourceKey: { type: String, required: true },
  policy: { type: Object, required: true },
  canEdit: { type: Boolean, default: false },
});
const { t } = useI18n();
const draft = reactive({});
const reason = ref('');
const command = ref(null);
watch(
  () => props.policy,
  policy => {
    Object.assign(draft, {
      maxAgeHours: policy.maxAgeHours,
      dailyLeadLimit: policy.dailyLeadLimit,
      allowUnknownConsent: policy.allowUnknownConsent,
    });
    reason.value = '';
    command.value = null;
  },
  { immediate: true }
);
function review() {
  if (!reason.value.trim()) return;
  command.value = {
    id: crypto.randomUUID(),
    action: 'imports.policy',
    target: props.sourceKey,
    baseRevision: props.policy.version,
    reason: reason.value.trim(),
    payload: { baseVersion: props.policy.version, ...draft },
  };
}
</script>

<template>
  <section class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <h2 class="text-lg font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.IMPORTS.POLICY') }}
    </h2>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.IMPORTS.POLICY_HELP') }}
    </p>
    <form v-if="!command" class="flex flex-col gap-3" @submit.prevent="review">
      <label class="text-sm text-n-slate-12"
        ><span> {{ t('K_PROMOTORA.IMPORTS.DAILY_LIMIT') }}</span
        ><input
          v-model.number="draft.dailyLeadLimit"
          type="number"
          required
          min="1"
          max="1000"
          step="1"
          :disabled="!canEdit"
      /></label>
      <label class="text-sm text-n-slate-12"
        ><span> {{ t('K_PROMOTORA.IMPORTS.MAX_AGE') }}</span
        ><input
          v-model.number="draft.maxAgeHours"
          type="number"
          required
          min="1"
          max="2160"
          step="1"
          :disabled="!canEdit"
      /></label>
      <label class="flex items-center gap-2 text-sm text-n-slate-12"
        ><input
          v-model="draft.allowUnknownConsent"
          type="checkbox"
          :disabled="!canEdit"
        /><span>
          {{ t('K_PROMOTORA.IMPORTS.DECLARED_CONSENT') }}
        </span></label
      >
      <div v-if="canEdit" class="flex flex-col gap-2">
        <label for="csv-policy-reason" class="text-sm text-n-slate-12">
          {{ t('K_PROMOTORA.COMMAND.REASON') }}
        </label>
        <input
          id="csv-policy-reason"
          v-model="reason"
          type="text"
          autocomplete="off"
          required
          maxlength="500"
        />
      </div>
      <Button
        v-if="canEdit"
        type="submit"
        :label="t('K_PROMOTORA.IMPORTS.REVIEW_POLICY')"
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
      :label="t('K_PROMOTORA.IMPORTS.CANCEL_REVIEW')"
      @click="command = null"
    />
  </section>
</template>
