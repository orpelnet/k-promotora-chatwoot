<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import Button from 'dashboard/components-next/button/Button.vue';
import api from 'dashboard/api/kPromotora';

const props = defineProps({
  conversationId: { type: [String, Number], required: true },
  operationId: { type: String, required: true },
});
const { t } = useI18n();
const accountId = useMapGetter('getCurrentAccountId');
const { canReadConversation, canOpenWorkerSignature } = useKPromotoraAccess();
const detail = ref(null);
const unavailable = ref(false);
const busy = ref(false);
const signatureState = ref('idle');
let version = 0;
let timer;
let checkId;
let expiresAt;
const POLL_INTERVAL_MS = 2000;
const MAX_POLLS = 45;

function stop() {
  clearTimeout(timer);
  timer = undefined;
}

async function load() {
  stop();
  version += 1;
  const current = version;
  detail.value = null;
  checkId = null;
  busy.value = false;
  unavailable.value = false;
  signatureState.value = 'idle';
  if (!canReadConversation.value) return;
  try {
    const { data } = await api.proposal(
      accountId.value,
      props.conversationId,
      props.operationId
    );
    if (current === version) detail.value = data;
  } catch {
    if (current === version) unavailable.value = true;
  }
}

async function poll(current, remaining) {
  if (current !== version) return;
  if (remaining <= 0 || Date.now() >= expiresAt) {
    signatureState.value = 'expired';
    busy.value = false;
    return;
  }
  try {
    const { data } = await api.signature(
      accountId.value,
      props.conversationId,
      props.operationId,
      checkId
    );
    if (current !== version) return;
    signatureState.value = data.state;
    if (data.state === 'pending') {
      timer = setTimeout(() => poll(current, remaining - 1), POLL_INTERVAL_MS);
    } else {
      busy.value = false;
      if (data.state === 'available') {
        timer = setTimeout(
          () => {
            signatureState.value = 'expired';
          },
          Math.max(0, Date.parse(data.expiresAt) - Date.now())
        );
      }
    }
  } catch {
    if (current !== version) return;
    signatureState.value = 'error';
    busy.value = false;
  }
}

async function verifySignature() {
  stop();
  version += 1;
  const current = version;
  busy.value = true;
  signatureState.value = 'pending';
  try {
    const { data } = await api.beginSignature(
      accountId.value,
      props.conversationId,
      props.operationId
    );
    if (current !== version) return;
    checkId = data.id;
    expiresAt = Date.parse(data.expiresAt);
    await poll(current, MAX_POLLS);
  } catch {
    if (current !== version) return;
    signatureState.value = 'error';
    busy.value = false;
  }
}

async function openSignature() {
  const current = version;
  busy.value = true;
  try {
    const { data } = await api.signature(
      accountId.value,
      props.conversationId,
      props.operationId,
      checkId,
      true
    );
    if (current !== version) return;
    const link = document.createElement('a');
    link.href = data.url;
    link.rel = 'noreferrer noopener';
    link.referrerPolicy = 'no-referrer';
    link.click();
  } catch {
    if (current === version) signatureState.value = 'error';
  } finally {
    if (current === version) busy.value = false;
  }
}

watch(
  [
    accountId,
    () => props.conversationId,
    () => props.operationId,
    canReadConversation,
    canOpenWorkerSignature,
  ],
  load,
  { immediate: true }
);
onBeforeUnmount(() => {
  version += 1;
  stop();
});
</script>

<template>
  <div class="mt-3 border-t border-n-weak pt-3">
    <p v-if="unavailable" role="alert">{{ t('K_PROMOTORA.UNAVAILABLE') }}</p>
    <template v-else-if="detail">
      <p class="font-medium text-n-slate-12">
        {{
          t('K_PROMOTORA.PROPOSAL.PARTNER_PRODUCT', {
            partner: detail.partner,
            product: detail.product,
          })
        }}
      </p>
      <p v-if="detail.hasPending" class="mt-2 text-n-amber-11">
        {{ t('K_PROMOTORA.PIVOT.PENDING_REVIEW') }}
      </p>
      <dl class="mt-2 grid grid-cols-2 gap-2">
        <dt>{{ t('K_PROMOTORA.STATE') }}</dt>
        <dd>{{ detail.status || t('K_PROMOTORA.NO_DATA') }}</dd>
        <dt>{{ t('K_PROMOTORA.PROPOSAL.REQUESTED_NET') }}</dt>
        <dd>{{ detail.requestedNet || t('K_PROMOTORA.NO_DATA') }}</dd>
        <dt>{{ t('K_PROMOTORA.PROPOSAL.INSTALLMENTS') }}</dt>
        <dd>{{ detail.installments || t('K_PROMOTORA.NO_DATA') }}</dd>
        <dt>{{ t('K_PROMOTORA.PROPOSAL.INSTALLMENT_AMOUNT') }}</dt>
        <dd>{{ detail.installmentAmount || t('K_PROMOTORA.NO_DATA') }}</dd>
        <dt>{{ t('K_PROMOTORA.PROPOSAL.OBSERVED_AT') }}</dt>
        <dd class="break-words">
          {{ detail.observedAt || t('K_PROMOTORA.NO_DATA') }}
        </dd>
      </dl>
      <div
        v-if="
          canOpenWorkerSignature &&
          detail.signatureChecksEnabled &&
          detail.signatureCheckAllowed !== false
        "
        class="mt-3 flex flex-col gap-2"
      >
        <p aria-live="polite">
          {{ t(`K_PROMOTORA.PROPOSAL.SIGNATURE.${signatureState}`) }}
        </p>
        <Button
          v-if="signatureState === 'available'"
          type="button"
          :label="t('K_PROMOTORA.PROPOSAL.OPEN_SIGNATURE')"
          :disabled="busy"
          @click="openSignature"
        />
        <Button
          v-else
          type="button"
          :label="t('K_PROMOTORA.PROPOSAL.CHECK_SIGNATURE')"
          :disabled="busy"
          @click="verifySignature"
        />
      </div>
    </template>
    <p v-else role="status">{{ t('K_PROMOTORA.PROPOSAL.LOADING') }}</p>
  </div>
</template>
