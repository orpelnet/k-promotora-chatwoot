<script setup>
import { computed, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';

const props = defineProps({
  accountId: { type: String, required: true },
  collection: { type: String, required: true },
  record: { type: Object, default: null },
  mode: { type: String, default: 'create' },
});
const emit = defineEmits(['close']);
const { t } = useI18n();
const entity = {
  partners: 'partner',
  products: 'product',
  accounts: 'account',
  bindings: 'binding',
}[props.collection];
const definition = {
  partner: ['code', 'name', 'kind'],
  product: ['code', 'name'],
  account: ['code', 'name', 'partner', 'adapter', 'credentialRef'],
  binding: [
    'partner',
    'product',
    'account',
    'externalProductCode',
    'financier',
  ],
};
const source = props.record ?? {};
const form = reactive({
  code: source.code ?? '',
  name: source.name ?? '',
  kind: source.kind ?? 'bank',
  partner: source.partner ?? '',
  product: source.product ?? '',
  account: source.account ?? '',
  adapter: source.adapter ?? 'presenca_clt_v1',
  credentialRef: '',
  externalProductCode: source.external_product_code ?? '',
  financier: source.financier ?? '',
});
const reason = ref('');
const command = ref(null);
const replaceCredential = ref(false);
const activation = computed(() =>
  ['enable', 'homologate'].includes(props.mode)
);
const enabled = !(source.active ?? source.enabled ?? source.homologated);

function review() {
  const selectedFields = definition[entity].filter(
    key =>
      key !== 'credentialRef' ||
      props.mode === 'create' ||
      replaceCredential.value
  );
  const payload = activation.value
    ? { enabled }
    : Object.fromEntries(
        selectedFields.map(key => [
          key,
          ['credentialRef', 'financier'].includes(key)
            ? form[key] || null
            : form[key],
        ])
      );
  command.value = {
    id: crypto.randomUUID(),
    action: `${entity}.${props.mode}`,
    target:
      entity === 'binding' ? (source.id ?? crypto.randomUUID()) : form.code,
    baseRevision: source.revision ?? 0,
    payload,
    reason: reason.value,
  };
}
</script>

<template>
  <section
    class="flex flex-col gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-5"
  >
    <div class="flex items-center justify-between gap-3">
      <h2 class="font-medium text-n-slate-12">
        {{ t(`K_PROMOTORA.COMMAND.ACTIONS.${entity}_${mode}`) }}
      </h2>
      <Button
        class="self-start shrink-0"
        size="sm"
        type="button"
        :label="t('K_PROMOTORA.COMMAND.CLOSE')"
        variant="ghost"
        @click="emit('close')"
      />
    </div>
    <form
      v-if="!command"
      class="grid gap-4 md:grid-cols-2"
      @submit.prevent="review"
    >
      <template v-if="!activation">
        <div
          v-for="field in definition[entity].filter(
            key =>
              key !== 'credentialRef' || mode === 'create' || replaceCredential
          )"
          :key="field"
          class="flex flex-col gap-2"
        >
          <label
            v-if="['kind', 'adapter'].includes(field)"
            :for="`hub-${field}`"
            class="text-sm font-medium text-n-slate-12"
          >
            {{ t(`K_PROMOTORA.COMMAND.FIELDS.${field}`) }}
          </label>
          <Select
            v-if="field === 'kind'"
            :id="`hub-${field}`"
            v-model="form[field]"
            :aria-label="t(`K_PROMOTORA.COMMAND.FIELDS.${field}`)"
            :options="
              ['integrator', 'bank', 'both'].map(value => ({
                value,
                label: t(`K_PROMOTORA.COMMAND.KINDS.${value}`),
              }))
            "
          />
          <Select
            v-else-if="field === 'adapter'"
            :id="`hub-${field}`"
            v-model="form[field]"
            :aria-label="t(`K_PROMOTORA.COMMAND.FIELDS.${field}`)"
            :options="[
              {
                value: 'presenca_clt_v1',
                label: t('K_PROMOTORA.COMMAND.ADAPTER_PRESENCA'),
              },
              {
                value: 'synthetic_v1',
                label: t('K_PROMOTORA.COMMAND.SYNTHETIC'),
              },
            ]"
          />
          <Input
            v-else
            v-model="form[field]"
            :label="t(`K_PROMOTORA.COMMAND.FIELDS.${field}`)"
            :disabled="field === 'code' && mode !== 'create'"
            :required="!['financier', 'credentialRef'].includes(field)"
            :maxlength="field === 'externalProductCode' ? 80 : 160"
          />
        </div>
        <label
          v-if="entity === 'account' && mode === 'update'"
          class="flex items-center gap-2 text-sm text-n-slate-12 md:col-span-2"
        >
          <Checkbox v-model="replaceCredential" />
          <span>{{ t('K_PROMOTORA.COMMAND.CREDENTIAL_HELP') }}</span>
        </label>
      </template>
      <p v-else class="text-sm text-n-slate-12 md:col-span-2">
        {{
          t(
            enabled
              ? 'K_PROMOTORA.COMMAND.ENABLE_HELP'
              : 'K_PROMOTORA.COMMAND.DISABLE_HELP'
          )
        }}
      </p>
      <Input
        v-model="reason"
        class="md:col-span-2"
        :label="t('K_PROMOTORA.COMMAND.REASON')"
        autocomplete="off"
        required
        maxlength="500"
      />
      <Button
        class="justify-self-start"
        size="sm"
        type="submit"
        :label="t('K_PROMOTORA.COMMAND.REVIEW')"
      />
    </form>
    <HubCommandSubmission
      v-if="command"
      :account-id="accountId"
      :command="command"
    />
  </section>
</template>
