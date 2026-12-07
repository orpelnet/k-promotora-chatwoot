<script setup>
import Select from 'dashboard/components-next/select/Select.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import MarketingPage from './MarketingPage.vue';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import TemplateFields from 'dashboard/components-next/Campaigns/WhatsAppCampaign/TemplateFields.vue';
import MessagePreviewCard from 'dashboard/components-next/Campaigns/WhatsAppCampaign/MessagePreviewCard.vue';
import { getTemplateKey } from 'dashboard/helper/templateHelper';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import HubCommandSubmission from './HubCommandSubmission.vue';
import MarketingConsent from './MarketingConsent.vue';

const route = useRoute();
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const rows = ref([]);
const options = ref({});
const consents = ref([]);
const detail = ref(null);
const form = ref({});
const templateId = ref(null);
const processedParams = ref({});
const selected = ref([]);
const command = ref(null);
const busy = ref(false);
const error = ref('');
const reason = ref('');
const reviewed = ref(false);
const query = ref('');
const templates = computed(
  () =>
    options.value.inboxes?.find(i => i.id === form.value.inbox_id)?.templates ??
    []
);
const template = computed(() =>
  templates.value.find(item => getTemplateKey(item) === templateId.value)
);
const account = computed(() => String(route.params.accountId));
const editable = computed(
  () =>
    !busy.value &&
    !command.value &&
    !detail.value?.campaign_id &&
    canChangeNative('marketing:edit')
);
const dirty = computed(
  () =>
    detail.value &&
    (JSON.stringify(form.value) !== JSON.stringify(detail.value.payload) ||
      JSON.stringify(selected.value) !==
        JSON.stringify(detail.value.payload.contact_ids) ||
      JSON.stringify(processedParams.value) !==
        JSON.stringify(detail.value.payload.template_params.processed_params) ||
      templateId.value !==
        getTemplateKey(
          templates.value.find(
            item =>
              item.name === detail.value.payload.template_params.name &&
              item.language === detail.value.payload.template_params.language
          ) ?? detail.value.payload.template_params
        ))
);
let generation = 0;
function open(row = null) {
  detail.value = row;
  form.value = row
    ? JSON.parse(JSON.stringify(row.payload))
    : {
        title: '',
        inbox_id: options.value.inboxes?.[0]?.id,
        product: 'clt',
        scheduled_at: new Date(Date.now() + 3600000).toISOString(),
      };
  selected.value = row?.payload.contact_ids ?? [];
  const params = row?.payload.template_params;
  const chosen = templates.value.find(
    item => item.name === params?.name && item.language === params?.language
  );
  templateId.value = params ? getTemplateKey(chosen ?? params) : null;
  processedParams.value = params?.processed_params ?? {};
  command.value = null;
  reviewed.value = false;
}
async function load() {
  generation += 1;
  const version = generation;
  busy.value = true;
  error.value = '';
  command.value = null;
  try {
    const [list, choices] = await Promise.all([
      api.messages(account.value),
      api.messageOptions(account.value, { query: query.value }),
    ]);
    if (version !== generation) return;
    rows.value = list.data.campaigns;
    consents.value = list.data.consents;
    options.value = choices.data;
    open(null);
    const pending = JSON.parse(
      sessionStorage.getItem(`kp-message-intent:${account.value}`) ?? 'null'
    );
    if (pending) {
      const { data } = await api.hubCommandStatus(
        account.value,
        pending.command
      );
      if (version !== generation) return;
      if (data.status === 'succeeded') {
        if (pending.action === 'consent')
          await api.authorizeMessageConsent(
            account.value,
            pending.target,
            pending.command
          );
        else
          await api.applyMessageDecision(
            account.value,
            pending.target,
            pending.command,
            pending.action
          );
        if (version !== generation) return;
        sessionStorage.removeItem(`kp-message-intent:${account.value}`);
        await load();
      }
    }
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
function localDate(value) {
  if (!value) return '';
  const date = new Date(value);
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000)
    .toISOString()
    .slice(0, 16);
}
async function contacts(after = null) {
  const version = generation;
  const { data } = await api.messageOptions(account.value, {
    query: query.value,
    ...(after ? { after } : {}),
  });
  if (version === generation) options.value = data;
}
async function save() {
  if (!editable.value || !template.value) return;
  busy.value = true;
  error.value = '';
  const version = generation;
  try {
    const { data } = await api.saveMessagePlan(account.value, {
      id: detail.value?.id ?? crypto.randomUUID(),
      revision: detail.value?.revision ?? 0,
      payload: {
        title: form.value.title,
        product: form.value.product,
        inbox_id: form.value.inbox_id,
        scheduled_at: form.value.scheduled_at,
        contact_ids: [...selected.value].sort((a, b) => a - b),
        message: 'preview',
        template_params: {
          name: template.value.name,
          language: template.value.language,
          processed_params: processedParams.value,
        },
      },
    });
    if (version === generation) {
      rows.value = [data, ...rows.value.filter(row => row.id !== data.id)];
      open(data);
    }
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.WORKSPACE.CHANGED';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function prepare(action, snapshot = detail.value) {
  if (
    busy.value ||
    (action !== 'consent' && dirty.value) ||
    !reviewed.value ||
    (snapshot?.reason ?? reason.value).trim().length < 10
  )
    return;
  busy.value = true;
  const version = generation;
  const justification = snapshot.reason ?? reason.value;
  try {
    const { data } = await api.prepareWorkspace(account.value, {
      id: crypto.randomUUID(),
      action: `marketing.messages.${action}`,
      target: snapshot.id,
      reason: justification,
      input: {
        version: snapshot.revision ?? snapshot.version,
        digest: snapshot.digest,
        expiresAt: new Date(Date.now() + 29 * 86400000).toISOString(),
        reviewed: true,
      },
    });
    if (version !== generation) return;
    command.value = data.command;
    sessionStorage.setItem(
      `kp-message-intent:${account.value}`,
      JSON.stringify({ command: data.command.id, target: snapshot.id, action })
    );
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.WORKSPACE.CHANGED';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function pause(id) {
  busy.value = true;
  try {
    await api.pauseMessagePlan(account.value, id);
    await load();
  } catch {
    error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    busy.value = false;
  }
}
watch(account, load, { immediate: true });
watch(
  [form, selected, processedParams, templateId, reviewed, reason],
  () => {
    command.value = null;
  },
  { deep: true }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <MarketingPage
    :title="t('K_PROMOTORA.MESSAGES.TITLE')"
    :description="t('K_PROMOTORA.MESSAGES.HELP')"
    :busy="busy"
    :ready="Boolean(options.inboxes)"
    :error="error"
    :new-label="t('K_PROMOTORA.MESSAGES.NEW')"
    @refresh="load"
    @create="open()"
  >
    <div class="flex flex-wrap gap-2">
      <Button
        v-for="row in rows"
        :key="row.id"
        variant="ghost"
        color="slate"
        :label="`${row.payload.title} · ${row.state}`"
        :disabled="busy"
        @click="open(row)"
      />
    </div>
    <fieldset
      :disabled="!editable"
      class="grid gap-5 rounded-xl border border-n-weak bg-n-solid-1 p-6 md:grid-cols-2"
    >
      <Input
        v-model="form.title"
        :label="t('K_PROMOTORA.MESSAGES.NAME')"
        maxlength="160"
      />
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
        type="datetime-local"
        :label="t('K_PROMOTORA.MESSAGES.SCHEDULE')"
        :model-value="localDate(form.scheduled_at)"
        @update:model-value="
          form.scheduled_at = $event ? new Date($event).toISOString() : null
        "
      />
      <div class="flex flex-col gap-3">
        <TemplateFields
          v-model:template-id="templateId"
          v-model:processed-params="processedParams"
          :templates="templates"
          :has-inbox="Boolean(form.inbox_id)"
        />
      </div>
      <MessagePreviewCard
        :template="template"
        :processed-params="processedParams"
      />
      <div class="col-span-full flex flex-col gap-3">
        <p class="mb-0 text-heading-3">
          {{ t('K_PROMOTORA.MESSAGES.AUDIENCE') }} · {{ selected.length }}
        </p>
        <div class="flex flex-wrap items-center gap-2">
          <Input v-model="query" :label="t('K_PROMOTORA.MESSAGES.CONTACT')" />
          <Button
            variant="faded"
            color="slate"
            :label="t('K_PROMOTORA.REFRESH')"
            @click="contacts()"
          />
          <Button
            v-if="options.contacts?.length > 50"
            variant="ghost"
            color="slate"
            :label="t('K_PROMOTORA.WORKSPACE.MORE_SEARCH')"
            @click="contacts(options.contacts[49].id)"
          />
        </div>
        <label
          v-for="contact in options.contacts?.slice(0, 50)"
          :key="contact.id"
          class="flex items-center gap-2 text-sm"
        >
          <Checkbox
            :model-value="selected.includes(contact.id)"
            @update:model-value="
              value =>
                (selected = value
                  ? [...selected, contact.id]
                  : selected.filter(id => id !== contact.id))
            "
          />
          <span>{{ contact.name }}</span>
        </label>
      </div>
      <Button
        class="self-start"
        :label="t('K_PROMOTORA.MESSAGES.SAVE')"
        :disabled="!editable"
        @click="save"
      />
    </fieldset>
    <section
      v-if="detail"
      class="flex flex-col gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-6"
    >
      <p class="whitespace-pre-wrap">{{ detail.payload.message }}</p>
      <p class="break-all text-xs text-n-slate-10">{{ detail.digest }}</p>
      <p v-for="(count, state) in detail.counts" :key="state">
        {{ t(`K_PROMOTORA.MESSAGES.STATES.${state}`) }} · {{ count }}
      </p>
      <label class="flex items-start gap-2">
        <Checkbox v-model="reviewed" />
        <span>{{ t('K_PROMOTORA.MESSAGES.REVIEWED') }}</span>
      </label>
      <Input
        v-model="reason"
        :label="t('K_PROMOTORA.MESSAGES.REASON')"
        maxlength="500"
      />
      <div class="flex flex-wrap gap-2">
        <Button
          :label="t('K_PROMOTORA.MESSAGES.APPROVE')"
          :disabled="
            busy ||
            dirty ||
            !reviewed ||
            detail.state !== 'draft' ||
            !canChangeNative('marketing:approve')
          "
          @click="prepare('approve')"
        />
        <Button
          :label="t('K_PROMOTORA.MESSAGES.SEND')"
          :disabled="
            busy ||
            dirty ||
            !reviewed ||
            !['approved', 'paused'].includes(detail.state) ||
            !options.send_enabled ||
            !canChangeNative('marketing:publish')
          "
          @click="prepare('schedule')"
        />
        <Button
          variant="faded"
          color="ruby"
          :label="t('K_PROMOTORA.MESSAGES.PAUSE')"
          :disabled="busy || !canChangeNative('marketing:pause')"
          @click="pause(detail.id)"
        />
      </div>
    </section>
    <MarketingConsent
      :key="account"
      :account-id="account"
      :consents="consents"
      :options="options"
      :disabled="busy"
      @review="
        snapshot => {
          reviewed = true;
          prepare('consent', snapshot);
        }
      "
      @refresh="load"
    />
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="account"
      :command="command"
      return-route="k_promotora_messages"
    />
  </MarketingPage>
</template>
