<script setup>
import Select from 'dashboard/components-next/select/Select.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import { reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
const props = defineProps({
  accountId: { type: String, required: true },
  consents: { type: Array, default: () => [] },
  options: { type: Object, required: true },
  disabled: Boolean,
});
const emit = defineEmits(['review', 'refresh']);
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const form = reactive({
  contact_id: null,
  inbox_id: null,
  product: 'clt',
  evidence: '',
  observed_at: '',
  expires_at: '',
});
const reviewed = ref(false);
const reason = ref('');
const busy = ref(false);
const error = ref(false);
let generation = 0;
watch(
  () => props.accountId,
  () => {
    generation += 1;
    Object.assign(form, {
      contact_id: null,
      inbox_id: null,
      product: 'clt',
      evidence: '',
      observed_at: '',
      expires_at: '',
    });
    reason.value = '';
    reviewed.value = false;
    error.value = false;
    busy.value = false;
  }
);
async function stage() {
  const version = generation;
  if (!reviewed.value || reason.value.trim().length < 10 || busy.value) return;
  busy.value = true;
  error.value = false;
  const account = props.accountId;
  try {
    const { data } = await api.createMessageConsent(account, {
      ...form,
      id: crypto.randomUUID(),
      observed_at: new Date(form.observed_at).toISOString(),
      expires_at: new Date(form.expires_at).toISOString(),
    });
    if (account === props.accountId && version === generation)
      emit('review', { ...data, reason: reason.value });
  } catch {
    if (account === props.accountId && version === generation)
      error.value = true;
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function revoke(id) {
  busy.value = true;
  try {
    await api.revokeMessageConsent(props.accountId, id);
    emit('refresh');
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
}
</script>

<template>
  <details class="rounded-xl border border-n-weak bg-n-solid-1 p-6">
    <summary class="cursor-pointer text-heading-2">
      {{ t('K_PROMOTORA.MESSAGES.CONSENT') }}
    </summary>
    <p class="mt-4 text-n-slate-11">
      {{ t('K_PROMOTORA.MESSAGES.CONSENT_HELP') }}
    </p>
    <p v-if="error" role="alert">{{ t('K_PROMOTORA.WORKSPACE.CHANGED') }}</p>
    <fieldset
      :disabled="disabled || busy || !canChangeNative('marketing:approve')"
      class="grid gap-4 md:grid-cols-2"
    >
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.MESSAGES.CONTACT') }}</span>
        <Select
          v-model="form.contact_id"
          :aria-label="t('K_PROMOTORA.MESSAGES.CONTACT')"
          :options="
            (options.contacts ?? []).map(contact => ({
              value: contact.id,
              label: contact.name,
            }))
          "
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.MESSAGES.INBOX') }}</span>
        <Select
          v-model="form.inbox_id"
          :aria-label="t('K_PROMOTORA.MESSAGES.INBOX')"
          :options="
            (options.inboxes ?? []).map(inbox => ({
              value: inbox.id,
              label: inbox.name,
            }))
          "
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.MESSAGES.PRODUCT') }}</span>
        <Select
          v-model="form.product"
          :aria-label="t('K_PROMOTORA.MESSAGES.PRODUCT')"
          :options="
            ['clt', 'inss', 'siape', 'fgts'].map(product => ({
              value: product,
              label: product.toUpperCase(),
            }))
          "
        />
      </div>
      <Input
        v-model="form.evidence"
        :label="t('K_PROMOTORA.MESSAGES.EVIDENCE')"
        maxlength="500"
      />
      <Input
        v-model="form.observed_at"
        type="datetime-local"
        :label="t('K_PROMOTORA.MESSAGES.OBSERVED')"
      />
      <Input
        v-model="form.expires_at"
        type="datetime-local"
        :label="t('K_PROMOTORA.MESSAGES.EXPIRES')"
      />
      <label class="col-span-full flex items-start gap-2">
        <Checkbox v-model="reviewed" />
        <span>{{ t('K_PROMOTORA.MESSAGES.CONSENT_REVIEWED') }}</span>
      </label>
      <Input
        v-model="reason"
        :label="t('K_PROMOTORA.MESSAGES.REASON')"
        maxlength="500"
      />
      <Button
        class="self-end"
        :disabled="!reviewed || reason.length < 10"
        :label="t('K_PROMOTORA.MESSAGES.REVIEW_CONSENT')"
        @click="stage"
      />
    </fieldset>
    <div
      v-for="consent in consents"
      :key="consent.id"
      class="my-3 flex flex-wrap items-center gap-3 text-sm"
    >
      <span>
        {{ consent.contact_id }} · {{ consent.product.toUpperCase() }} ·
        {{ consent.expires_at }}
      </span>
      <span v-if="!consent.authorization_id">{{
        t('K_PROMOTORA.MESSAGES.PENDING')
      }}</span>
      <Button
        v-if="!consent.revoked_at"
        variant="faded"
        color="ruby"
        :disabled="busy || disabled || !canChangeNative('marketing:pause')"
        :label="t('K_PROMOTORA.MESSAGES.REVOKE')"
        @click="revoke(consent.id)"
      />
    </div>
  </details>
</template>
