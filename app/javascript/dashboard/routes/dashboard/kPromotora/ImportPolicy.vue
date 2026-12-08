<script setup>
import { reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Input from 'dashboard/components-next/input/Input.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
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
      <div class="grid gap-4 sm:grid-cols-2">
        <Input
          v-model="draft.dailyLeadLimit"
          type="number"
          min="1"
          max="1000"
          step="1"
          required
          :disabled="!canEdit"
          :label="t('K_PROMOTORA.IMPORTS.DAILY_LIMIT')"
        />
        <Input
          v-model="draft.maxAgeHours"
          type="number"
          min="1"
          max="2160"
          step="1"
          required
          :disabled="!canEdit"
          :label="t('K_PROMOTORA.IMPORTS.MAX_AGE')"
        />
      </div>
      <label class="flex items-center gap-2 text-sm text-n-slate-12">
        <Checkbox v-model="draft.allowUnknownConsent" :disabled="!canEdit" />
        <span>{{ t('K_PROMOTORA.IMPORTS.DECLARED_CONSENT') }}</span>
      </label>
      <Input
        v-if="canEdit"
        id="csv-policy-reason"
        v-model="reason"
        autocomplete="off"
        required
        maxlength="500"
        :label="t('K_PROMOTORA.COMMAND.REASON')"
      />
      <Button
        v-if="canEdit"
        class="self-start shrink-0"
        size="sm"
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
      class="self-start shrink-0"
      size="sm"
      :label="t('K_PROMOTORA.IMPORTS.CANCEL_REVIEW')"
      @click="command = null"
    />
  </section>
</template>
