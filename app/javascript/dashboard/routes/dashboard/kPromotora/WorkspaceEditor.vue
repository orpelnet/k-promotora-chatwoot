<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';

const props = defineProps({
  resource: { type: String, required: true },
  detail: { type: Object, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['review']);
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const reason = ref('');
const action = ref('stop');
const target = ref('clt');
const remoteId = ref('');
const minutes = ref(60);
const consentMessageId = ref('');
const messageRemoteId = ref('');
const uncertainMessage = ref('');
const consentConfirmed = ref(false);
const contractReference = ref('');
const evidenceReference = ref('');
const observedAt = ref('');
const expiresAt = ref('');
const fields = reactive({});
const settings = reactive({});
const fieldNames = computed(() => [
  ...(props.resource === 'leads' ? ['nome', 'telefone', 'matricula'] : []),
  'email',
  ...['cep', 'rua', 'numero', 'complemento', 'bairro', 'cidade', 'estado'].map(
    key => `endereco.${key}`
  ),
  ...[
    'codigoBanco',
    'agencia',
    'conta',
    'digitoConta',
    'formaCredito',
    'chavePix',
    'tipoChavePixId',
  ].map(key => `dadosBancarios.${key}`),
]);
watch(
  () => props.detail,
  detail => {
    reason.value = '';
    consentConfirmed.value = false;
    remoteId.value = '';
    consentMessageId.value = '';
    messageRemoteId.value = '';
    uncertainMessage.value = '';
    contractReference.value = '';
    evidenceReference.value = '';
    observedAt.value = '';
    expiresAt.value = '';
    Object.keys(settings).forEach(key => {
      delete settings[key];
    });
    Object.keys(fields).forEach(key => {
      delete fields[key];
    });
    fieldNames.value.forEach(path => {
      const value = path
        .split('.')
        .reduce((part, key) => part?.[key], detail.fields);
      fields[path] = String(value ?? '');
    });
    Object.entries(detail.catalog ?? {}).forEach(([key, spec]) => {
      settings[key] =
        spec.type === 'secret'
          ? ''
          : (detail.settings?.[key]?.value ?? spec.default);
    });
  },
  { immediate: true }
);
const changesAllowed = computed(() =>
  canChangeNative(props.resource === 'leads' ? 'leads:edit' : 'recovery:edit')
);
const canEdit = computed(
  () =>
    !props.disabled &&
    changesAllowed.value &&
    (props.resource !== 'leads' || props.detail.editable) &&
    !props.detail.submitted
);
function review(actionName, targetId, input) {
  if (reason.value.trim().length < 10) return;
  emit('review', {
    action: actionName,
    target: String(targetId),
    input,
    reason: reason.value.trim(),
  });
}
function save() {
  const values = {};
  Object.entries(fields).forEach(([path, value]) => {
    const [group, key] = path.split('.');
    if (key) {
      values[group] ??= {};
      values[group][key] = value;
    } else values[group] = value;
  });
  review(
    `${props.resource === 'leads' ? 'leads' : 'recovery'}.save`,
    props.detail.id,
    {
      version: props.detail.version,
      fields: values,
      ...(props.resource === 'leads'
        ? { baseContentHash: props.detail.baseContentHash }
        : {}),
    }
  );
}
function requestSubmit() {
  review('recovery.submit', props.detail.id, {
    version: props.detail.version,
    confirm: true,
    requestId: crypto.randomUUID(),
  });
}
function homologate() {
  if (
    ![observedAt.value, expiresAt.value].every(value =>
      Number.isFinite(Date.parse(value))
    )
  )
    return;
  review('adapter.homologate', props.detail.id, {
    version: props.detail.revision,
    adapter: props.detail.adapter,
    contractReference: contractReference.value,
    evidenceReference: evidenceReference.value,
    observedAt: new Date(observedAt.value).toISOString(),
    expiresAt: new Date(expiresAt.value).toISOString(),
  });
}
function operation() {
  let selectedTarget = target.value;
  if (action.value === 'configure') selectedTarget = 'settings';
  if (action.value === 'clean') selectedTarget = 'queues';
  const changed = {};
  Object.entries(props.detail.catalog ?? {}).forEach(([key, spec]) => {
    if (
      spec.type === 'secret'
        ? settings[key] !== ''
        : settings[key] !==
          (props.detail.settings?.[key]?.value ?? spec.default)
    )
      changed[key] = settings[key];
  });
  review('operations.command', selectedTarget, {
    action: action.value,
    revision: props.detail.revision,
    ...(action.value === 'configure' ? { settings: changed } : {}),
  });
}
</script>

<template>
  <section class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <h2 class="text-lg font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.WORKSPACE.REVIEW') }}
    </h2>
    <template v-if="['leads', 'recovery'].includes(resource)">
      <p class="text-sm text-n-slate-11">
        {{ detail.name }} · {{ detail.phone }} · {{ detail.state }}
      </p>
      <p
        v-if="detail.needsSourceReview || detail.sourceChanged"
        role="alert"
        class="text-sm text-n-amber-11"
      >
        {{ t('K_PROMOTORA.WORKSPACE.SOURCE_CHANGED') }}
      </p>
      <form class="grid gap-3 md:grid-cols-2" @submit.prevent="save">
        <div v-for="path in fieldNames" :key="path" class="flex flex-col gap-1">
          <label :for="`native-${path}`" class="text-sm text-n-slate-12">{{
            t(`K_PROMOTORA.WORKSPACE.FIELDS.${path.replace('.', '_')}`)
          }}</label>
          <input
            :id="`native-${path}`"
            v-model="fields[path]"
            type="text"
            autocomplete="off"
            maxlength="160"
            :disabled="!canEdit"
          />
        </div>
        <Button
          v-if="canEdit"
          type="submit"
          :disabled="reason.trim().length < 10"
          :label="t('K_PROMOTORA.WORKSPACE.REVIEW_SAVE')"
        />
      </form>
      <Button
        v-if="
          resource === 'recovery' &&
          canChangeNative('recovery:submit') &&
          !detail.submitted
        "
        :disabled="disabled || reason.trim().length < 10"
        :label="t('K_PROMOTORA.WORKSPACE.REQUEST_SUBMIT')"
        @click="requestSubmit"
      />
    </template>
    <template v-if="resource === 'operations'">
      <form class="flex flex-col gap-3" @submit.prevent="operation">
        <label for="native-action" class="text-sm text-n-slate-12">{{
          t('K_PROMOTORA.WORKSPACE.ACTION')
        }}</label>
        <select id="native-action" v-model="action" :disabled="disabled">
          <option
            v-for="value in [
              'stop',
              'clean',
              'configure',
              ...(detail.startAllowed ? ['start', 'restart'] : []),
            ]"
            :key="value"
            :value="value"
          >
            {{ t(`K_PROMOTORA.WORKSPACE.ACTIONS.${value}`) }}
          </option>
        </select>
        <label
          v-if="['stop', 'start', 'restart'].includes(action)"
          for="native-target"
          class="text-sm text-n-slate-12"
          >{{ t('K_PROMOTORA.WORKSPACE.TARGET') }}</label
        >
        <select
          v-if="['stop', 'start', 'restart'].includes(action)"
          id="native-target"
          v-model="target"
          :disabled="disabled"
        >
          <option value="clt">{{ t('K_PROMOTORA.CLT_WORKER') }}</option>
          <option value="sales">{{ t('K_PROMOTORA.WORKSPACE.SALES') }}</option>
        </select>
        <div v-if="action === 'configure'" class="grid gap-3 md:grid-cols-2">
          <div
            v-for="(spec, key) in detail.catalog"
            :key="key"
            class="flex flex-col gap-1"
          >
            <label :for="`setting-${key}`" class="text-sm text-n-slate-12">{{
              spec.label
            }}</label>
            <input
              v-if="spec.type === 'boolean'"
              :id="`setting-${key}`"
              v-model="settings[key]"
              type="checkbox"
              :disabled="disabled"
            />
            <input
              v-else-if="spec.type === 'number'"
              :id="`setting-${key}`"
              v-model.number="settings[key]"
              type="number"
              :min="spec.min"
              :max="spec.max"
              :disabled="disabled"
            />
            <input
              v-else
              :id="`setting-${key}`"
              v-model="settings[key]"
              :type="spec.type === 'secret' ? 'password' : 'text'"
              autocomplete="off"
              :disabled="disabled"
            />
          </div>
        </div>
        <Button
          v-if="canChangeNative('operations:command')"
          type="submit"
          :disabled="
            disabled ||
            !detail.fresh ||
            !detail.accountMatches ||
            reason.trim().length < 10
          "
          :label="t('K_PROMOTORA.WORKSPACE.REVIEW_OPERATION')"
        />
      </form>
      <div
        v-if="canChangeNative('operations:pause')"
        class="flex flex-wrap items-center gap-3"
      >
        <label for="native-pause" class="text-sm text-n-slate-12">{{
          t('K_PROMOTORA.WORKSPACE.PAUSE_MINUTES')
        }}</label
        ><input
          id="native-pause"
          v-model.number="minutes"
          type="number"
          min="1"
          max="1440"
          :disabled="disabled"
        />
        <Button
          :disabled="disabled || reason.trim().length < 10"
          :label="t('K_PROMOTORA.WORKSPACE.PAUSE')"
          @click="
            review('operations.pause', 'manual', { paused: true, minutes })
          "
        />
        <Button
          :disabled="disabled || reason.trim().length < 10"
          :label="t('K_PROMOTORA.WORKSPACE.RESUME')"
          @click="
            review('operations.pause', 'manual', { paused: false, minutes })
          "
        />
      </div>
    </template>
    <template v-if="resource === 'proposals'">
      <p class="text-sm text-n-slate-12">
        {{ detail.remote_id }} · {{ detail.product }} · {{ detail.status }}
      </p>
      <div
        v-if="
          detail.origin === 'worker' &&
          detail.crm_state === 'unknown' &&
          canChangeNative('proposals:reconcile')
        "
        class="flex flex-col gap-3"
      >
        <label for="native-remote" class="text-sm text-n-slate-12">{{
          t('K_PROMOTORA.WORKSPACE.REMOTE_ID')
        }}</label
        ><input
          id="native-remote"
          v-model="remoteId"
          type="text"
          inputmode="numeric"
          :disabled="disabled"
        />
        <Button
          :disabled="disabled || reason.trim().length < 10 || !remoteId"
          :label="t('K_PROMOTORA.WORKSPACE.RECONCILE')"
          @click="review('crm.reconcile', detail.id, { remoteId })"
        />
      </div>
      <div
        v-if="canChangeNative('proposal:send') && !detail.terminal"
        class="flex flex-col gap-3"
      >
        <label for="native-consent-message" class="text-sm text-n-slate-12">{{
          t('K_PROMOTORA.WORKSPACE.CONSENT_MESSAGE')
        }}</label
        ><input
          id="native-consent-message"
          v-model="consentMessageId"
          type="text"
          inputmode="numeric"
          :disabled="disabled"
        />
        <label class="flex items-center gap-2 text-sm text-n-slate-12"
          ><input
            v-model="consentConfirmed"
            type="checkbox"
            :disabled="disabled"
          />{{ t('K_PROMOTORA.WORKSPACE.CONSENT_CONFIRMED') }}</label
        >
        <Button
          :disabled="
            disabled ||
            !consentConfirmed ||
            !consentMessageId ||
            reason.trim().length < 10
          "
          :label="t('K_PROMOTORA.WORKSPACE.SEND_SIGNATURE')"
          @click="
            review('signature.send', detail.id, {
              conversationId: String(detail.conversation_id),
              consentMessageId,
              consentConfirmed,
            })
          "
        />
      </div>
      <ul class="text-sm text-n-slate-11">
        <li v-for="item in detail.reconciliations" :key="item.id">
          {{ item.state }} · {{ item.created_at }}
        </li>
      </ul>
    </template>
    <div
      v-if="
        resource === 'proposals' &&
        canChangeNative('proposals:reconcile') &&
        detail.messages?.some(item => item.state === 'unknown')
      "
      class="flex flex-col gap-3"
    >
      <label for="native-unknown-message" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.WORKSPACE.UNKNOWN_MESSAGE')
      }}</label>
      <select
        id="native-unknown-message"
        v-model="uncertainMessage"
        :disabled="disabled"
      >
        <option value="">
          {{ t('K_PROMOTORA.WORKSPACE.SELECT_REQUEST') }}
        </option>
        <option
          v-for="item in detail.messages.filter(
            message => message.state === 'unknown'
          )"
          :key="item.id"
          :value="item.id"
        >
          {{ item.created_at }}
        </option>
      </select>
      <label for="native-message-remote" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.WORKSPACE.VERIFIED_MESSAGE_ID')
      }}</label>
      <input
        id="native-message-remote"
        v-model="messageRemoteId"
        type="text"
        inputmode="numeric"
        :disabled="disabled"
      />
      <Button
        :disabled="
          disabled ||
          !uncertainMessage ||
          !messageRemoteId ||
          reason.trim().length < 10
        "
        :label="t('K_PROMOTORA.WORKSPACE.RECONCILE_MESSAGE')"
        @click="
          review('signature.reconcile', detail.id, {
            requestId: uncertainMessage,
            remoteId: messageRemoteId,
          })
        "
      />
    </div>
    <ul v-if="resource === 'proposals'" class="text-sm text-n-slate-11">
      <li v-for="item in detail.messages" :key="item.id">
        {{ t('K_PROMOTORA.WORKSPACE.SIGNATURE_DELIVERY') }} · {{ item.state }} ·
        {{ item.created_at }}
      </li>
      <li v-for="item in detail.messageReconciliations" :key="item.id">
        {{ t('K_PROMOTORA.WORKSPACE.RECONCILE_MESSAGE') }} · {{ item.state }}
      </li>
    </ul>
    <form
      v-if="resource === 'adapters' && canChangeNative('adapters:homologate')"
      class="flex flex-col gap-3"
      @submit.prevent="homologate"
    >
      <p class="text-sm text-n-slate-11">
        {{ detail.name }} · {{ detail.adapter }}
      </p>
      <p class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.WORKSPACE.HOMOLOGATION_HELP') }}
      </p>
      <label for="adapter-contract" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.WORKSPACE.CONTRACT_REFERENCE')
      }}</label>
      <input
        id="adapter-contract"
        v-model="contractReference"
        type="text"
        required
        maxlength="500"
        :disabled="disabled"
      />
      <label for="adapter-evidence" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.WORKSPACE.EVIDENCE_REFERENCE')
      }}</label>
      <input
        id="adapter-evidence"
        v-model="evidenceReference"
        type="text"
        required
        maxlength="500"
        :disabled="disabled"
      />
      <label for="adapter-observed" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.WORKSPACE.OBSERVED_AT')
      }}</label>
      <input
        id="adapter-observed"
        v-model="observedAt"
        type="datetime-local"
        required
        :disabled="disabled"
      />
      <label for="adapter-expiry" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.WORKSPACE.EXPIRES_AT')
      }}</label>
      <input
        id="adapter-expiry"
        v-model="expiresAt"
        type="datetime-local"
        required
        :disabled="disabled"
      />
      <Button
        type="submit"
        :disabled="
          disabled ||
          reason.trim().length < 10 ||
          !detail.definition?.realExecution
        "
        :label="t('K_PROMOTORA.WORKSPACE.HOMOLOGATE')"
      />
    </form>
    <div class="flex flex-col gap-1">
      <label for="native-reason" class="text-sm text-n-slate-12">{{
        t('K_PROMOTORA.COMMAND.REASON')
      }}</label
      ><input
        id="native-reason"
        v-model="reason"
        type="text"
        minlength="10"
        maxlength="300"
        autocomplete="off"
        :disabled="disabled"
      />
    </div>
    <p class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.WORKSPACE.REVIEW_HELP') }}
    </p>
  </section>
</template>
