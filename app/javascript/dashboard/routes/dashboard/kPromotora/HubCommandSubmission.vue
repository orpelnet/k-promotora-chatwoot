<script setup>
import { computed, onBeforeUnmount, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  accountId: { type: String, required: true },
  command: { type: Object, required: true },
  returnRoute: { type: String, default: 'k_promotora_hub' },
  returnResource: { type: String, default: '' },
});
const { t } = useI18n();
const loading = ref(false);
const error = ref('');
let active = true;
const details = computed(() =>
  Object.entries(props.command.payload).filter(
    ([key]) =>
      ![
        'rules',
        'source',
        'bindings',
        'scope',
        'credentialRef',
        'reviewDigest',
        'baseBatchId',
        'draftId',
      ].includes(key)
  )
);

function valueText(value) {
  if (value === 'parallel') return t('K_PROMOTORA.PIVOT.PARALLEL');
  if (value === 'cascade') return t('K_PROMOTORA.PIVOT.CASCADE');
  if (typeof value === 'boolean')
    return t(value ? 'K_PROMOTORA.COMMAND.YES' : 'K_PROMOTORA.COMMAND.NO');
  if (Array.isArray(value)) return value.map(valueText).join(', ');
  return value ?? t('K_PROMOTORA.NO_DATA');
}

async function submit() {
  if (loading.value) return;
  loading.value = true;
  error.value = '';
  try {
    const { data } = await api.confirmHub(props.accountId, {
      command: props.command,
    });
    if (!active) return;
    sessionStorage.setItem(`kp-hub-command:${props.accountId}`, data.commandId);
    sessionStorage.setItem(
      `kp-command-return:${props.accountId}`,
      props.returnRoute
    );
    sessionStorage.setItem(
      `kp-command-resource:${props.accountId}`,
      props.returnResource
    );
    window.location.assign(data.authorizationUrl);
  } catch (failure) {
    if (!active) return;
    if (failure.response?.status === 429) {
      error.value = 'K_PROMOTORA.COMMAND.RATE_LIMITED';
    } else if (failure.response?.status === 403) {
      error.value = 'K_PROMOTORA.FORBIDDEN';
    } else {
      error.value = 'K_PROMOTORA.UNAVAILABLE';
    }
  } finally {
    if (active) loading.value = false;
  }
}

onBeforeUnmount(() => {
  active = false;
});
</script>

<template>
  <div class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <h3 class="font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.COMMAND.REVIEW') }}
    </h3>
    <p class="text-sm text-n-slate-11">
      {{
        t(`K_PROMOTORA.COMMAND.ACTIONS.${command.action.replaceAll('.', '_')}`)
      }}
      · {{ command.target }}
    </p>
    <p class="text-sm text-n-slate-12">{{ command.reason }}</p>
    <p class="text-sm text-n-slate-11">
      {{
        t('K_PROMOTORA.COMMAND.BASE_REVISION', {
          revision: command.baseRevision,
        })
      }}
    </p>
    <dl class="grid gap-3 text-sm text-n-slate-12">
      <div
        v-for="[field, value] in details"
        :key="field"
        class="flex flex-wrap justify-between gap-2"
      >
        <dt class="text-n-slate-11">
          {{ t(`K_PROMOTORA.COMMAND.FIELDS.${field}`) }}
        </dt>
        <dd class="break-all">{{ valueText(value) }}</dd>
      </div>
    </dl>
    <p
      v-if="
        command.action.startsWith('account.') &&
        ['create', 'update'].includes(command.action.split('.')[1])
      "
      class="text-sm text-n-slate-11"
    >
      {{
        t(
          !Object.hasOwn(command.payload, 'credentialRef')
            ? 'K_PROMOTORA.COMMAND.CREDENTIAL_PRESERVED'
            : command.payload.credentialRef
              ? 'K_PROMOTORA.COMMAND.CREDENTIAL_REPLACED'
              : 'K_PROMOTORA.COMMAND.CREDENTIAL_REMOVED'
        )
      }}
    </p>
    <ol
      v-if="command.payload.rules"
      class="list-none space-y-3 text-sm text-n-slate-12"
    >
      <li v-for="rule in command.payload.rules" :key="rule.id">
        <p>
          {{ rule.name }} ·
          {{
            t(
              rule.enabled
                ? 'K_PROMOTORA.HUB.ENABLED'
                : 'K_PROMOTORA.HUB.DISABLED'
            )
          }}
        </p>
        <p class="text-n-slate-11">
          {{ t(`K_PROMOTORA.COMMAND.FACTS.${rule.field.replace('.', '_')}`) }} ·
          {{ t(`K_PROMOTORA.COMMAND.OPERATORS.${rule.operator}`) }} ·
          {{
            rule.operator === 'ageRange'
              ? `${rule.min}–${rule.max}`
              : valueText(rule.value)
          }}
        </p>
      </li>
    </ol>
    <div
      v-if="command.payload.source"
      class="text-sm text-n-slate-11 break-all"
    >
      <p>
        {{ t('K_PROMOTORA.COMMAND.SOURCE') }}:
        {{ command.payload.source.reference }}
      </p>
      <p>
        {{ t('K_PROMOTORA.COMMAND.OBSERVED_AT') }}:
        {{ command.payload.source.observedAt }}
      </p>
      <p>
        {{ t('K_PROMOTORA.COMMAND.EXPIRES_AT') }}:
        {{ command.payload.source.expiresAt }}
      </p>
    </div>
    <ol
      v-if="command.payload.bindings"
      class="list-none space-y-2 text-sm text-n-slate-12"
    >
      <li
        v-for="(binding, index) in command.payload.bindings"
        :key="binding"
        class="break-all"
      >
        {{
          t('K_PROMOTORA.COMMAND.BINDING_PRIORITY', { priority: index + 1 })
        }}: {{ binding }}
      </li>
    </ol>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.COMMAND.IDENTITY_HELP') }}
    </p>
    <Button
      type="button"
      :label="t('K_PROMOTORA.COMMAND.CONFIRM_SUBMIT')"
      :disabled="loading"
      :is-loading="loading"
      @click="submit"
    />
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
  </div>
</template>
