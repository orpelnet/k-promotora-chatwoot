<script setup>
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import contacts from 'dashboard/api/contacts';
import Button from 'dashboard/components-next/button/Button.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import MarketingPage from './MarketingPage.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';
const route = useRoute();
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const state = ref({});
const caps = ref({});
const detail = ref(null);
const form = ref({});
const audience = ref([]);
const people = ref([]);
const query = ref('');
const page = ref(1);
const reason = ref('');
const reviewed = ref(false);
const busy = ref(false);
const error = ref('');
const command = ref(null);
const account = computed(() => String(route.params.accountId));
let generation = 0;
const editable = computed(
  () =>
    !busy.value &&
    !command.value &&
    !detail.value?.remote_id &&
    canChangeNative('marketing:edit')
);
const dirty = computed(
  () =>
    detail.value &&
    JSON.stringify({
      ...form.value,
      contactIds: [...audience.value].sort((a, b) => a - b),
    }) !== JSON.stringify(detail.value.payload)
);
function open(row = null) {
  detail.value = row;
  form.value = row
    ? JSON.parse(JSON.stringify(row.payload))
    : {
        name: '',
        inboxId: null,
        channel: 'sms',
        product: 'clt',
        purpose: 'marketing',
        text: '',
        contactIds: [],
      };
  audience.value = row?.payload.contactIds ?? [];
  command.value = null;
  reviewed.value = false;
}
async function load() {
  generation += 1;
  const version = generation;
  busy.value = true;
  error.value = '';
  try {
    const [list, cap] = await Promise.all([
      api.workspace(account.value, 'core-campaigns'),
      api.workspace(
        account.value,
        'core-campaigns',
        '00000000-0000-4000-8000-000000000000'
      ),
    ]);
    if (version !== generation) return;
    state.value = list.data;
    caps.value = cap.data;
    open();
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function search() {
  const version = generation;
  try {
    const { data } = await contacts.search(query.value, page.value);
    if (version === generation) people.value = data.payload;
  } catch {
    error.value = 'K_PROMOTORA.UNAVAILABLE';
  }
}
async function select(id) {
  generation += 1;
  const version = generation;
  busy.value = true;
  try {
    const { data } = await api.workspace(account.value, 'core-campaigns', id);
    if (version === generation) open(data);
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function prepare(action) {
  if (busy.value || reason.value.trim().length < 10) return;
  if (action !== 'save' && (!reviewed.value || dirty.value)) return;
  busy.value = true;
  const version = generation;
  try {
    const campaign = {
      ...form.value,
      contactIds: [...audience.value].sort((a, b) => a - b),
    };
    const { data } = await api.prepareWorkspace(account.value, {
      id: crypto.randomUUID(),
      action: `marketing.core.${action}`,
      target: detail.value?.id ?? crypto.randomUUID(),
      reason: reason.value,
      input:
        action === 'save'
          ? { version: detail.value?.revision ?? 0, campaign }
          : {
              version: detail.value.revision,
              digest: detail.value.digest,
              reviewed: true,
            },
    });
    if (version === generation) command.value = data.command;
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.WORKSPACE.CHANGED';
  } finally {
    if (version === generation) busy.value = false;
  }
}
watch(
  account,
  () => {
    state.value = {};
    caps.value = {};
    people.value = [];
    audience.value = [];
    load();
  },
  { immediate: true }
);
watch(
  [form, audience, reason, reviewed],
  () => {
    command.value = null;
  },
  { deep: true }
);
function inboxChanged() {
  const i = caps.value.inboxes?.find(item => item.id === form.value.inboxId);
  form.value.channel = i?.channel ?? 'sms';
  if (i?.channel !== 'email') delete form.value.subject;
}
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <MarketingPage
    :title="t('K_PROMOTORA.CORE.TITLE')"
    :description="
      t('K_PROMOTORA.CORE.HELP', { limit: caps.smsMonthlyLimitUsd ?? 50 })
    "
    :busy="busy"
    :ready="Boolean(state.campaigns)"
    :error="error"
    :new-label="t('K_PROMOTORA.MESSAGES.NEW')"
    @refresh="load"
    @create="open()"
  >
    <div class="flex flex-wrap gap-2">
      <Button
        v-for="row in state.campaigns"
        :key="row.id"
        variant="ghost"
        color="slate"
        :label="row.payload.name"
        :disabled="busy"
        @click="select(row.id)"
      />
    </div>
    <fieldset
      :disabled="!editable"
      class="grid gap-5 rounded-xl border border-n-weak bg-n-solid-1 p-6 md:grid-cols-2"
    >
      <Input
        v-model="form.name"
        :label="t('K_PROMOTORA.MESSAGES.NAME')"
        maxlength="100"
      />
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.MESSAGES.INBOX') }}</span>
        <Select
          v-model="form.inboxId"
          :aria-label="t('K_PROMOTORA.MESSAGES.INBOX')"
          :options="
            (caps.inboxes ?? []).map(inbox => ({
              value: inbox.id,
              label: inbox.channel.toUpperCase(),
            }))
          "
          @update:model-value="inboxChanged"
        />
      </div>
      <Input
        v-if="form.channel === 'email'"
        v-model="form.subject"
        :label="t('K_PROMOTORA.CORE.SUBJECT')"
        maxlength="200"
      />
      <TextArea
        id="core-campaign-message"
        v-model="form.text"
        :label="t('K_PROMOTORA.CORE.TEXT')"
        :max-length="form.channel === 'sms' ? 320 : 50000"
        show-character-count
        resize
      />
      <div class="col-span-full flex flex-col gap-3">
        <div class="flex flex-wrap items-end gap-2">
          <Input v-model="query" :label="t('K_PROMOTORA.MESSAGES.CONTACT')" />
          <Button
            variant="faded"
            color="slate"
            :label="t('K_PROMOTORA.REFRESH')"
            @click="
              page = 1;
              search();
            "
          />
          <Button
            variant="ghost"
            color="slate"
            :label="t('K_PROMOTORA.WORKSPACE.MORE_SEARCH')"
            @click="
              page += 1;
              search();
            "
          />
        </div>
        <label
          v-for="person in people"
          :key="person.id"
          class="flex items-center gap-2"
        >
          <Checkbox
            :model-value="audience.includes(person.id)"
            @update:model-value="
              value =>
                (audience = value
                  ? [...audience, person.id]
                  : audience.filter(id => id !== person.id))
            "
          />
          <span>{{ person.name }}</span>
        </label>
        <p class="text-sm text-n-slate-11">
          {{ t('K_PROMOTORA.CORE.AUDIENCE', { count: audience.length }) }}
        </p>
      </div>
    </fieldset>
    <section
      class="flex flex-col gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-6"
    >
      <Input
        v-model="reason"
        :label="t('K_PROMOTORA.MESSAGES.REASON')"
        maxlength="500"
      />
      <label class="flex items-start gap-2">
        <Checkbox v-model="reviewed" />
        <span>{{ t('K_PROMOTORA.MESSAGES.REVIEWED') }}</span>
      </label>
      <div class="flex flex-wrap gap-2">
        <Button
          :disabled="!editable"
          :label="t('K_PROMOTORA.MESSAGES.SAVE')"
          @click="prepare('save')"
        />
        <Button
          v-for="action in [
            'approve',
            'create',
            'dispatch',
            'refresh',
            'reconcile',
          ]"
          :key="action"
          variant="faded"
          color="slate"
          :label="t(`K_PROMOTORA.CORE.ACTIONS.${action}`)"
          :disabled="
            busy ||
            !detail ||
            dirty ||
            !reviewed ||
            !canChangeNative(
              action === 'approve'
                ? 'marketing:approve'
                : ['refresh', 'reconcile'].includes(action)
                  ? 'marketing:reconcile'
                  : 'marketing:publish'
            ) ||
            (action === 'dispatch' && !state.dispatchEnabled)
          "
          @click="prepare(action)"
        />
      </div>
    </section>
    <section
      v-if="detail"
      class="flex flex-col gap-2 rounded-xl border border-n-weak bg-n-solid-1 p-6"
    >
      <p>
        {{ detail.review }} ·
        {{ detail.observed_at ?? t('K_PROMOTORA.NO_DATA') }}
      </p>
      <p v-for="count in detail.observation?.counts" :key="count.status">
        {{ t(`K_PROMOTORA.CORE.STATES.${count.status}`) }} · {{ count.count }}
      </p>
      <p v-for="operation in detail.commands" :key="operation.id">
        {{ t(`K_PROMOTORA.CORE.ACTIONS.${operation.action}`) }} ·
        {{ operation.state }}
      </p>
    </section>
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="account"
      :command="command"
      return-route="k_promotora_core"
    />
  </MarketingPage>
</template>
