<script setup>
import { onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';

const route = useRoute();
const router = useRouter();
const { t } = useI18n();
const accountId = String(route.params.accountId);
const authorization = {
  state: route.query.state,
  code: route.query.code,
  ...(typeof route.query.iss === 'string' ? { issuer: route.query.iss } : {}),
};
const commandId = ref(
  typeof route.query.commandId === 'string'
    ? route.query.commandId
    : sessionStorage.getItem(`kp-hub-command:${accountId}`)
);
const savedReturn = sessionStorage.getItem(`kp-command-return:${accountId}`);
const returnRoute = [
  'k_promotora_imports',
  'k_promotora_workspace',
  'k_promotora_messages',
  'k_promotora_core',
  'k_promotora_studio',
  'k_promotora_efficiency',
  'settings_integrations_k_promotora_meta',
].includes(savedReturn)
  ? savedReturn
  : 'k_promotora_hub';
const savedResource = sessionStorage.getItem(
  `kp-command-resource:${accountId}`
);
const returnResource = [
  'leads',
  'recovery',
  'operations',
  'proposals',
  'adapters',
  'marketing',
].includes(savedResource)
  ? savedResource
  : 'leads';
const state = ref('checking');
const error = ref('');
const POLL_INTERVAL_MS = 1500;
const MAX_POLLS = 40;
let polls = 0;
let active = true;
let timer;

function receive(data, nextPoll) {
  commandId.value = data.id;
  state.value =
    data.status === 'succeeded' && data.result?.accepted
      ? 'accepted'
      : data.status;
  if (data.status === 'pending' && polls < MAX_POLLS) {
    polls += 1;
    timer = setTimeout(nextPoll, POLL_INTERVAL_MS);
  }
}

async function checkStatus() {
  clearTimeout(timer);
  if (!commandId.value) return;
  error.value = '';
  try {
    const { data } = await api.hubCommandStatus(accountId, commandId.value);
    if (active) receive(data, checkStatus);
  } catch (failure) {
    if (!active) return;
    state.value = 'unknown';
    error.value =
      failure.response?.status === 403
        ? 'K_PROMOTORA.FORBIDDEN'
        : 'K_PROMOTORA.COMMAND.NO_CONFIRMED_SUBMISSION';
  }
}

onMounted(async () => {
  // Remove one-use authorization material from browser history before any API call.
  await router.replace({
    name: 'k_promotora_confirmation',
    params: { accountId },
    query: commandId.value ? { commandId: commandId.value } : {},
  });
  if (!active) return;
  if (
    typeof authorization.state !== 'string' ||
    typeof authorization.code !== 'string'
  ) {
    state.value = 'unknown';
    if (commandId.value) await checkStatus();
    else error.value = 'K_PROMOTORA.COMMAND.NO_CONFIRMED_SUBMISSION';
    return;
  }
  try {
    const { data } = await api.completeHub(accountId, { ...authorization });
    if (!active) return;
    receive(data, checkStatus);
    await router.replace({
      name: 'k_promotora_confirmation',
      params: { accountId },
      query: { commandId: data.id },
    });
  } catch (failure) {
    if (!active) return;
    state.value = 'unknown';
    error.value =
      failure.response?.status === 403
        ? 'K_PROMOTORA.FORBIDDEN'
        : 'K_PROMOTORA.COMMAND.NO_CONFIRMED_SUBMISSION';
  } finally {
    authorization.code = undefined;
    authorization.state = undefined;
  }
});

function stop() {
  active = false;
  clearTimeout(timer);
}
watch(() => route.params.accountId, stop);
onBeforeUnmount(stop);
</script>

<template>
  <section class="flex flex-col gap-5 p-8 bg-n-background overflow-auto">
    <h1 class="text-xl font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.COMMAND.REVIEW') }}
    </h1>
    <p role="status" class="text-sm text-n-slate-12">
      {{ t(`K_PROMOTORA.COMMAND.STATUS.${state}`) }}
    </p>
    <p v-if="state === 'rejected'" class="text-sm text-n-ruby-11">
      {{ t('K_PROMOTORA.COMMAND.REJECTED_HELP') }}
    </p>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <Button
      v-if="commandId && ['pending', 'unknown'].includes(state)"
      type="button"
      :label="t('K_PROMOTORA.REFRESH')"
      @click="checkStatus"
    />
    <router-link
      :to="{
        name: returnRoute,
        params: {
          accountId,
          ...(returnRoute === 'k_promotora_workspace'
            ? { resource: returnResource }
            : {}),
        },
      }"
      class="text-sm text-n-blue-11"
    >
      {{ t('K_PROMOTORA.COMMAND.BACK') }}
    </router-link>
  </section>
</template>
