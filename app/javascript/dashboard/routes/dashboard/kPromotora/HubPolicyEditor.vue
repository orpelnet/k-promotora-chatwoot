<script setup>
import { onBeforeUnmount, onMounted, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';

const props = defineProps({
  accountId: { type: String, required: true },
  target: { type: String, required: true },
  scope: { type: String, default: 'product' },
  mode: { type: String, default: 'rules' },
});
const emit = defineEmits(['close']);
const { t } = useI18n();
const schema = ref({ fields: {}, operators: {} });
const loading = ref(true);
const loaded = ref(false);
const error = ref('');
const revision = ref(0);
const command = ref(null);
const rules = ref([]);
const bindings = ref([]);
const routingMode = ref('parallel');
const reason = ref('');
const source = reactive({ reference: '', observedAt: '', expiresAt: '' });
let active = true;
const MAX_RULES = 100;
const MAX_BINDINGS = 20;

function localDate(value) {
  if (!value) return '';
  const date = new Date(value);
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000)
    .toISOString()
    .slice(0, -1);
}

onMounted(async () => {
  try {
    const [definition, current] = await Promise.all([
      api.hub(props.accountId, 'policy-schema', {}),
      api.hub(props.accountId, props.mode === 'rules' ? 'rules' : 'route', {
        target: props.target,
        ...(props.mode === 'rules' ? { scope: props.scope } : {}),
      }),
    ]);
    if (!active) return;
    loaded.value = true;
    schema.value = definition.data;
    revision.value = current.data.revision;
    rules.value = (current.data.rules ?? []).map(rule => ({
      ...rule,
      valuesText: Array.isArray(rule.value) ? rule.value.join('\n') : '',
    }));
    bindings.value = current.data.bindings ?? [];
    routingMode.value = current.data.mode ?? 'parallel';
    source.reference = current.data.source_reference ?? '';
    source.observedAt = localDate(current.data.observed_at);
    source.expiresAt = localDate(current.data.expires_at);
  } catch {
    if (active) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (active) loading.value = false;
  }
});

function resetRule(rule) {
  rule.operator = schema.value.operators[schema.value.fields[rule.field]][0];
  rule.value = schema.value.fields[rule.field] === 'boolean' ? false : '';
}

function changeOperator(rule) {
  if (schema.value.fields[rule.field] === 'boolean') {
    rule.value = ['in', 'notIn'].includes(rule.operator) ? [] : false;
  }
}

function booleanValue(rule, value, selected) {
  rule.value = selected
    ? [...new Set([...rule.value, value])]
    : rule.value.filter(item => item !== value);
}
function addRule() {
  rules.value.push({
    id: crypto.randomUUID(),
    name: '',
    enabled: true,
    stage: 'eligibility',
    field: 'person.documentStatus',
    operator: 'eq',
    value: '',
    valuesText: '',
    min: 0,
    max: 120,
  });
}

function serializeRule(rule) {
  const value = Object.fromEntries(
    ['id', 'name', 'enabled', 'stage', 'field', 'operator'].map(key => [
      key,
      rule[key],
    ])
  );
  if (rule.operator === 'ageRange')
    return { ...value, min: Number(rule.min), max: Number(rule.max) };
  if (rule.operator === 'monthsGte')
    return { ...value, value: Number(rule.value) };
  if (rule.operator === 'isNull') return value;
  if (['in', 'notIn'].includes(rule.operator))
    return {
      ...value,
      value:
        schema.value.fields[rule.field] === 'boolean'
          ? rule.value
          : rule.valuesText
              .split('\n')
              .map(item => item.trim())
              .filter(Boolean),
    };
  return { ...value, value: rule.value };
}

function review() {
  try {
    const payload =
      props.mode === 'rules'
        ? {
            scope: props.scope,
            rules: rules.value.map(serializeRule),
            source: {
              reference: source.reference,
              observedAt: new Date(source.observedAt).toISOString(),
              expiresAt: new Date(source.expiresAt).toISOString(),
            },
          }
        : { bindings: [...bindings.value], mode: routingMode.value };
    command.value = {
      id: crypto.randomUUID(),
      action: `${props.mode}.publish`,
      target: props.target,
      baseRevision: revision.value,
      payload,
      reason: reason.value,
    };
  } catch {
    error.value = 'K_PROMOTORA.COMMAND.INVALID';
  }
}

onBeforeUnmount(() => {
  active = false;
});
</script>

<template>
  <section
    class="flex flex-col gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-5"
  >
    <div class="flex items-center justify-between gap-3">
      <h2 class="break-words text-heading-3 text-n-slate-12">
        {{ t(`K_PROMOTORA.COMMAND.ACTIONS.${mode}_publish`) }} · {{ target }}
      </h2>
      <Button
        size="sm"
        type="button"
        :label="t('K_PROMOTORA.COMMAND.CLOSE')"
        variant="ghost"
        @click="emit('close')"
      />
    </div>
    <p v-if="loading" class="text-sm text-n-slate-11">
      {{ t('K_PROMOTORA.COMMAND.LOADING') }}
    </p>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <form
      v-if="loaded && !command"
      class="flex flex-col gap-4"
      @submit.prevent="review"
    >
      <p class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.COMMAND.BASE_REVISION', { revision }) }}
      </p>
      <template v-if="mode === 'rules'">
        <p class="text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.COMMAND.RULE_HELP') }}
        </p>
        <div
          v-for="(rule, index) in rules"
          :key="rule.id"
          class="grid gap-4 rounded-lg border border-n-weak p-4 md:grid-cols-2"
        >
          <Input
            v-model="rule.name"
            :label="t('K_PROMOTORA.COMMAND.FIELDS.name')"
            autocomplete="off"
            required
            maxlength="160"
          />
          <div class="flex flex-col gap-2">
            <span class="text-heading-3 text-n-slate-12">{{
              t('K_PROMOTORA.COMMAND.FACT')
            }}</span>
            <Select
              v-model="rule.field"
              :aria-label="t('K_PROMOTORA.COMMAND.FACT')"
              :options="
                Object.keys(schema.fields).map(value => ({
                  value,
                  label: t(
                    `K_PROMOTORA.COMMAND.FACTS.${value.replace('.', '_')}`
                  ),
                }))
              "
              @update:model-value="resetRule(rule)"
            />
          </div>
          <div class="flex flex-col gap-2">
            <span class="text-heading-3 text-n-slate-12">{{
              t('K_PROMOTORA.COMMAND.CONDITION')
            }}</span>
            <Select
              v-model="rule.operator"
              :aria-label="t('K_PROMOTORA.COMMAND.CONDITION')"
              :options="
                schema.operators[schema.fields[rule.field]].map(value => ({
                  value,
                  label: t(`K_PROMOTORA.COMMAND.OPERATORS.${value}`),
                }))
              "
              @update:model-value="changeOperator(rule)"
            />
          </div>
          <template v-if="rule.operator === 'ageRange'">
            <Input
              v-model="rule.min"
              type="number"
              min="0"
              max="120"
              required
              :label="t('K_PROMOTORA.COMMAND.MINIMUM')"
            />
            <Input
              v-model="rule.max"
              type="number"
              min="0"
              max="120"
              required
              :label="t('K_PROMOTORA.COMMAND.MAXIMUM')"
            />
          </template>
          <div
            v-else-if="rule.operator !== 'isNull'"
            class="flex flex-col gap-2"
          >
            <template v-if="schema.fields[rule.field] === 'boolean'">
              <span class="text-heading-3 text-n-slate-12">{{
                t('K_PROMOTORA.COMMAND.VALUE')
              }}</span>
              <template v-if="['in', 'notIn'].includes(rule.operator)">
                <label
                  v-for="value in [true, false]"
                  :key="String(value)"
                  class="flex items-center gap-2 text-sm text-n-slate-12"
                >
                  <Checkbox
                    :model-value="rule.value.includes(value)"
                    @update:model-value="booleanValue(rule, value, $event)"
                  />
                  <span>{{
                    t(
                      value
                        ? 'K_PROMOTORA.COMMAND.YES'
                        : 'K_PROMOTORA.COMMAND.NO'
                    )
                  }}</span>
                </label>
              </template>
              <Select
                v-else
                v-model="rule.value"
                :aria-label="t('K_PROMOTORA.COMMAND.VALUE')"
                :options="
                  [true, false].map(value => ({
                    value,
                    label: t(
                      value
                        ? 'K_PROMOTORA.COMMAND.YES'
                        : 'K_PROMOTORA.COMMAND.NO'
                    ),
                  }))
                "
              />
            </template>
            <TextArea
              v-else-if="['in', 'notIn'].includes(rule.operator)"
              v-model="rule.valuesText"
              :label="t('K_PROMOTORA.COMMAND.VALUE')"
              :placeholder="t('K_PROMOTORA.COMMAND.ONE_PER_LINE')"
              :max-length="10000"
              required
            />
            <Input
              v-else
              v-model="rule.value"
              :type="rule.operator === 'monthsGte' ? 'number' : 'text'"
              :label="t('K_PROMOTORA.COMMAND.VALUE')"
              required
            />
          </div>
          <label class="flex items-center gap-2 text-sm text-n-slate-12"
            ><Checkbox v-model="rule.enabled" /><span>{{
              t('K_PROMOTORA.HUB.ENABLED')
            }}</span></label
          >
          <Button
            class="justify-self-start"
            size="sm"
            type="button"
            :label="t('K_PROMOTORA.COMMAND.REMOVE')"
            variant="ghost"
            @click="rules.splice(index, 1)"
          />
        </div>
        <Button
          class="self-start"
          size="sm"
          type="button"
          :label="t('K_PROMOTORA.COMMAND.ADD_RULE')"
          :disabled="rules.length >= MAX_RULES"
          variant="ghost"
          @click="addRule"
        />
        <Input
          v-model="source.reference"
          :label="t('K_PROMOTORA.COMMAND.SOURCE')"
          autocomplete="off"
          required
          maxlength="500"
        />
        <div class="grid gap-4 md:grid-cols-2">
          <Input
            v-model="source.observedAt"
            type="datetime-local"
            step="0.001"
            required
            :label="t('K_PROMOTORA.COMMAND.OBSERVED_AT')"
          />
          <Input
            v-model="source.expiresAt"
            type="datetime-local"
            step="0.001"
            required
            :label="t('K_PROMOTORA.COMMAND.EXPIRES_AT')"
          />
        </div>
      </template>
      <template v-else>
        <p class="text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.COMMAND.ROUTE_HELP') }}
        </p>
        <Select
          v-model="routingMode"
          :aria-label="t('K_PROMOTORA.PIVOT.MODE')"
          :options="[
            { value: 'parallel', label: t('K_PROMOTORA.PIVOT.PARALLEL') },
            { value: 'cascade', label: t('K_PROMOTORA.PIVOT.CASCADE') },
          ]"
        />
        <div
          v-for="(_, index) in bindings"
          :key="index"
          class="flex flex-wrap items-end gap-3"
        >
          <Input
            v-model="bindings[index]"
            class="min-w-64 flex-1"
            :label="
              t('K_PROMOTORA.COMMAND.BINDING_PRIORITY', { priority: index + 1 })
            "
            autocomplete="off"
            required
          />
          <Button
            size="sm"
            type="button"
            :label="t('K_PROMOTORA.COMMAND.REMOVE')"
            variant="ghost"
            @click="bindings.splice(index, 1)"
          />
        </div>
        <Button
          class="self-start"
          size="sm"
          type="button"
          :label="t('K_PROMOTORA.COMMAND.ADD_BINDING')"
          variant="ghost"
          :disabled="bindings.length >= MAX_BINDINGS"
          @click="bindings.push('')"
        />
      </template>
      <Input
        v-model="reason"
        :label="t('K_PROMOTORA.COMMAND.REASON')"
        autocomplete="off"
        required
        maxlength="500"
      />
      <Button
        class="self-start"
        size="sm"
        type="submit"
        :label="t('K_PROMOTORA.COMMAND.REVIEW')"
        :disabled="mode === 'route' && !bindings.length"
      />
    </form>
    <HubCommandSubmission
      v-if="command"
      :account-id="accountId"
      :command="command"
    />
  </section>
</template>
