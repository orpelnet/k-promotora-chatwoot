<script setup>
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import MarketingPage from './MarketingPage.vue';
import HubCommandSubmission from './HubCommandSubmission.vue';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
const route = useRoute();
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const account = computed(() => String(route.params.accountId));
const items = ref([]);
const detail = ref(null);
const form = ref({});
const assets = ref([]);
const command = ref(null);
const busy = ref(false);
const error = ref('');
const upload = ref({
  kind: 'image',
  format: 'STORIES',
  title: '',
  copy: '',
  sourceReference: '',
  rightsConfirmed: false,
  start: 0,
  end: 3,
  crop: { left: 0, top: 0, width: 1, height: 1 },
});
const aiPlans = ref([]);
const planId = ref('');
const file = ref(null);
const selectedIndex = ref(0);
const preview = ref('');
const previewType = ref('');
const reason = ref('');
const reviewed = ref(false);
const plannedAt = ref('');
const reference = ref('');
const dirty = computed(
  () =>
    detail.value &&
    JSON.stringify(form.value) !== JSON.stringify(detail.value.payload)
);
const editable = computed(
  () => !busy.value && !command.value && canChangeNative('marketing:edit')
);
let generation = 0;
let previewGeneration = 0;
function clearPreview() {
  if (preview.value) URL.revokeObjectURL(preview.value);
  preview.value = '';
}
function open(row = null) {
  detail.value = row;
  form.value = row
    ? JSON.parse(JSON.stringify(row.payload))
    : {
        name: '',
        product: 'clt',
        kind: 'image',
        destination: 'instagram_organic',
        caption: '',
        mediaIds: [],
        source: {
          reference: '',
          observedAt: new Date().toISOString(),
          expiresAt: new Date(Date.now() + 7 * 86400000).toISOString(),
        },
      };
  assets.value = row?.media ?? [];
  selectedIndex.value = 0;
  command.value = null;
  reviewed.value = false;
  clearPreview();
}
async function load() {
  generation += 1;
  const version = generation;
  busy.value = true;
  error.value = '';
  try {
    const { data } = await api.workspace(account.value, 'content-studio');
    if (version === generation) {
      items.value = data.items;
      aiPlans.value = data.aiPlans ?? [];
      open();
    }
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function select(id) {
  generation += 1;
  const version = generation;
  busy.value = true;
  try {
    const { data } = await api.workspace(account.value, 'content-studio', id);
    if (version === generation) open(data);
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function importPlan() {
  if (!planId.value || !editable.value) return;
  const owner = account.value;
  const version = generation;
  busy.value = true;
  error.value = '';
  try {
    const { data } = await api.workspace(owner, 'marketing', planId.value);
    const asset = data.approval?.selectedAsset;
    if (!asset) throw Error('media');
    const fileData = await api.creativeMedia(owner, data.id, asset.id);
    if (version !== generation) return;
    const bytes = await fileData.data.arrayBuffer();
    const checksum = Array.from(
      new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))
    )
      .map(v => v.toString(16).padStart(2, '0'))
      .join('');
    if (checksum !== asset.checksum) throw Error('checksum');
    if (version !== generation) return;
    open();
    const brief = data.brief;
    Object.assign(form.value, {
      name: brief.name,
      product: brief.product,
      caption: brief.copy,
      source: {
        reference: brief.source.reference,
        observedAt: brief.source.observedAt,
        expiresAt: brief.source.expiresAt,
      },
    });
    upload.value.crop = { left: 0, top: 0, width: 1, height: 1 };
    upload.value.kind = 'image';
    upload.value.format = brief.format;
    upload.value.title = '';
    upload.value.copy = '';
    upload.value.sourceReference =
      asset.source_reference || `AI campaign ${data.id}`;
    upload.value.rightsConfirmed = false;
    file.value = new File([fileData.data], 'ai-creative.png', {
      type: fileData.data.type,
    });
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (version === generation) busy.value = false;
  }
}
function readFile(value) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result.split(',')[1]);
    reader.onerror = reject;
    reader.readAsDataURL(value);
  });
}
async function stage(slideshow = false) {
  const owner = account.value;
  if (!editable.value || !upload.value.rightsConfirmed) return;
  const version = generation;
  busy.value = true;
  error.value = '';
  try {
    if (file.value && file.value.size > 12 * 1024 * 1024) throw Error('size');
    const input = {
      ...upload.value,
      id: crypto.randomUUID(),
      product: form.value.product,
      ...(slideshow
        ? { kind: 'slideshow', slides: [...form.value.mediaIds] }
        : { ...(file.value ? { base64: await readFile(file.value) } : {}) }),
    };
    if (version !== generation) return;
    const { data } = await api.contentUpload(owner, input);
    if (version !== generation) return;
    assets.value.push(data);
    if (data.mime === 'video/mp4') {
      form.value.mediaIds = [data.id];
      form.value.kind = 'video';
      selectedIndex.value = 0;
    } else {
      form.value.mediaIds.push(data.id);
      selectedIndex.value = form.value.mediaIds.length - 1;
      if (form.value.mediaIds.length > 1) form.value.kind = 'carousel';
    }
    file.value = null;
  } catch {
    if (version === generation)
      error.value = 'K_PROMOTORA.STUDIO.MEDIA_INVALID';
  } finally {
    if (version === generation) busy.value = false;
  }
}
async function showMedia(id) {
  previewGeneration += 1;
  const version = previewGeneration;
  clearPreview();
  if (!id) return;
  const owner = generation;
  try {
    const { data, headers } = await api.contentMedia(account.value, id);
    const bytes = await data.arrayBuffer();
    const digest = Array.from(
      new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))
    )
      .map(b => b.toString(16).padStart(2, '0'))
      .join('');
    if (digest !== headers['x-creative-checksum']) throw Error('checksum');
    if (version === previewGeneration && owner === generation) {
      previewType.value = data.type;
      preview.value = URL.createObjectURL(data);
    }
  } catch {
    if (version === previewGeneration && owner === generation)
      error.value = 'K_PROMOTORA.STUDIO.MEDIA_INVALID';
  }
}
async function prepare(action) {
  if (busy.value || reason.value.trim().length < 10) return;
  if (action !== 'save' && (!reviewed.value || dirty.value || !detail.value))
    return;
  const version = generation;
  busy.value = true;
  try {
    const input =
      action === 'save'
        ? { version: detail.value?.revision ?? 0, content: form.value }
        : {
            version: detail.value.revision,
            digest: detail.value.digest,
            reviewed: true,
            ...(action === 'plan'
              ? { plannedAt: new Date(plannedAt.value).toISOString() }
              : {}),
            ...(action === 'published' ? { reference: reference.value } : {}),
          };
    const { data } = await api.prepareWorkspace(account.value, {
      id: crypto.randomUUID(),
      action: `marketing.content.${action}`,
      target: detail.value?.id ?? crypto.randomUUID(),
      reason: reason.value,
      input,
    });
    if (version === generation) command.value = data.command;
  } catch {
    if (version === generation) error.value = 'K_PROMOTORA.WORKSPACE.CHANGED';
  } finally {
    if (version === generation) busy.value = false;
  }
}
function move(index, offset) {
  const target = index + offset;
  if (target < 0 || target >= form.value.mediaIds.length) return;
  const ids = [...form.value.mediaIds];
  [ids[index], ids[target]] = [ids[target], ids[index]];
  form.value.mediaIds = ids;
  selectedIndex.value = target;
}
function localDate(value) {
  if (!value) return '';
  const date = new Date(value);
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000)
    .toISOString()
    .slice(0, 16);
}
watch(
  account,
  () => {
    aiPlans.value = [];
    planId.value = '';
    items.value = [];
    detail.value = null;
    assets.value = [];
    file.value = null;
    Object.assign(upload.value, {
      title: '',
      copy: '',
      sourceReference: '',
      rightsConfirmed: false,
    });
    plannedAt.value = '';
    reference.value = '';
    clearPreview();
    open();
    reason.value = '';
    load();
  },
  { immediate: true }
);
watch(() => form.value.mediaIds?.[selectedIndex.value], showMedia);
watch(
  [form, reason, reviewed, plannedAt, reference],
  () => {
    command.value = null;
  },
  { deep: true }
);
onBeforeUnmount(() => {
  generation += 1;
  previewGeneration += 1;
  clearPreview();
});
</script>

<template>
  <MarketingPage
    :title="t('K_PROMOTORA.STUDIO.TITLE')"
    :description="t('K_PROMOTORA.STUDIO.HELP')"
    :busy="busy"
    :ready="!busy || items.length > 0"
    :error="error"
    :new-label="t('K_PROMOTORA.STUDIO.NEW')"
    @refresh="load"
    @create="open()"
  >
    <div class="grid gap-3 md:grid-cols-2">
      <article
        v-for="item in items"
        :key="item.id"
        class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
      >
        <Button
          variant="ghost"
          color="slate"
          :label="item.payload.name"
          :disabled="busy"
          @click="select(item.id)"
        />
        <p class="mb-0 mt-2 text-sm text-n-slate-11">
          {{ item.planned_at ?? t('K_PROMOTORA.STUDIO.UNSCHEDULED') }} ·
          {{ t(`K_PROMOTORA.STUDIO.STATES.${item.state}`) }}
        </p>
        <p
          v-if="Date.parse(item.payload.source.expiresAt) < Date.now()"
          class="text-n-ruby-11"
        >
          {{ t('K_PROMOTORA.STUDIO.SOURCE_EXPIRED') }}
        </p>
      </article>
    </div>
    <div v-if="aiPlans.length" class="flex flex-wrap items-end gap-3">
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.STUDIO.AI_PLAN') }}</span>
        <Select
          v-model="planId"
          :aria-label="t('K_PROMOTORA.STUDIO.AI_PLAN')"
          :options="aiPlans.map(plan => ({ value: plan.id, label: plan.name }))"
        />
      </div>
      <Button
        :label="t('K_PROMOTORA.STUDIO.IMPORT_PLAN')"
        :disabled="!editable || !planId"
        @click="importPlan"
      />
    </div>
    <fieldset
      :disabled="!editable"
      class="grid gap-5 rounded-xl border border-n-weak bg-n-solid-1 p-6 md:grid-cols-2"
    >
      <Input
        v-model="form.name"
        :label="t('K_PROMOTORA.MESSAGES.NAME')"
        maxlength="160"
      />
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
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.STUDIO.KIND') }}</span>
        <Select
          v-model="form.kind"
          :aria-label="t('K_PROMOTORA.STUDIO.KIND')"
          :options="
            ['image', 'video', 'carousel'].map(kind => ({
              value: kind,
              label: t(`K_PROMOTORA.STUDIO.KINDS.${kind}`),
            }))
          "
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.STUDIO.DESTINATION') }}</span>
        <Select
          v-model="form.destination"
          :aria-label="t('K_PROMOTORA.STUDIO.DESTINATION')"
          :options="
            ['instagram_organic', 'facebook_organic', 'meta_ads', 'export'].map(
              dest => ({
                value: dest,
                label: t(`K_PROMOTORA.STUDIO.DESTINATIONS.${dest}`),
              })
            )
          "
        />
      </div>
      <TextArea
        id="content-caption"
        v-model="form.caption"
        :label="t('K_PROMOTORA.STUDIO.CAPTION')"
        :max-length="2200"
        show-character-count
        resize
      />
      <Input
        v-model="form.source.reference"
        :label="t('K_PROMOTORA.MESSAGES.EVIDENCE')"
        maxlength="500"
      />
      <Input
        type="datetime-local"
        :label="t('K_PROMOTORA.STUDIO.SOURCE_OBSERVED')"
        :model-value="localDate(form.source.observedAt)"
        @update:model-value="
          form.source.observedAt = $event
            ? new Date($event).toISOString()
            : null
        "
      />
      <Input
        type="datetime-local"
        :label="t('K_PROMOTORA.STUDIO.SOURCE_EXPIRES')"
        :model-value="localDate(form.source.expiresAt)"
        @update:model-value="
          form.source.expiresAt = $event ? new Date($event).toISOString() : null
        "
      />
    </fieldset>
    <fieldset
      :disabled="!editable"
      class="grid gap-5 rounded-xl border border-n-weak bg-n-solid-1 p-6 md:grid-cols-2"
    >
      <legend class="px-2 text-heading-2">
        {{ t('K_PROMOTORA.STUDIO.EDITOR') }}
      </legend>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.STUDIO.INPUT') }}</span>
        <Select
          v-model="upload.kind"
          :aria-label="t('K_PROMOTORA.STUDIO.INPUT')"
          :options="
            ['image', 'video'].map(kind => ({
              value: kind,
              label: t(`K_PROMOTORA.STUDIO.KINDS.${kind}`),
            }))
          "
        />
        <input
          type="file"
          accept="image/png,image/jpeg,video/mp4"
          class="w-full min-w-0 text-sm"
          @change="file = $event.target.files[0]"
        />
      </div>
      <div class="flex flex-col gap-2">
        <span>{{ t('K_PROMOTORA.STUDIO.FORMAT') }}</span>
        <Select
          v-model="upload.format"
          :aria-label="t('K_PROMOTORA.STUDIO.FORMAT')"
          :options="
            ['STORIES', 'FEED', 'CAROUSEL'].map(format => ({
              value: format,
              label: format,
            }))
          "
        />
      </div>
      <Input
        v-model="upload.title"
        :label="t('K_PROMOTORA.STUDIO.OVERLAY')"
        maxlength="60"
      />
      <TextArea
        id="content-generated-copy"
        v-model="upload.copy"
        :label="t('K_PROMOTORA.STUDIO.GENERATED_COPY')"
        :max-length="1200"
        resize
      />
      <Input
        v-for="field in ['left', 'top', 'width', 'height']"
        :key="field"
        v-model="upload.crop[field]"
        type="number"
        :label="t(`K_PROMOTORA.STUDIO.CROP.${field}`)"
        min="0"
        max="1"
        step="0.05"
      />
      <Input
        v-if="upload.kind === 'video'"
        v-model="upload.start"
        type="number"
        :label="t('K_PROMOTORA.STUDIO.START')"
        min="0"
        max="179"
        step="0.1"
      />
      <Input
        v-if="upload.kind === 'video'"
        v-model="upload.end"
        type="number"
        :label="t('K_PROMOTORA.STUDIO.END')"
        min="1"
        max="180"
        step="0.1"
      />
      <Input
        v-model="upload.sourceReference"
        :label="t('K_PROMOTORA.STUDIO.RIGHTS_SOURCE')"
        maxlength="500"
      />
      <label class="flex items-start gap-2">
        <Checkbox v-model="upload.rightsConfirmed" />
        <span>{{ t('K_PROMOTORA.STUDIO.RIGHTS') }}</span>
      </label>
      <div class="col-span-full flex flex-wrap gap-2">
        <Button
          :disabled="!upload.rightsConfirmed"
          :label="t('K_PROMOTORA.STUDIO.RENDER')"
          @click="stage()"
        />
        <Button
          variant="faded"
          color="slate"
          :disabled="!upload.rightsConfirmed || form.mediaIds.length < 2"
          :label="t('K_PROMOTORA.STUDIO.SLIDESHOW')"
          @click="stage(true)"
        />
      </div>
    </fieldset>
    <section
      class="flex flex-col gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-6"
    >
      <h2 class="text-heading-2">{{ t('K_PROMOTORA.STUDIO.FINAL_FILES') }}</h2>
      <div
        v-for="(id, index) in form.mediaIds"
        :key="id"
        class="flex flex-wrap gap-2"
      >
        <Button
          variant="faded"
          color="slate"
          :label="String(index + 1)"
          @click="
            selectedIndex = index;
            showMedia(id);
          "
        />
        <Button
          variant="ghost"
          color="slate"
          :label="t('K_PROMOTORA.STUDIO.UP')"
          :disabled="!editable || index === 0"
          @click="move(index, -1)"
        />
        <Button
          variant="ghost"
          color="slate"
          :label="t('K_PROMOTORA.STUDIO.DOWN')"
          :disabled="!editable || index === form.mediaIds.length - 1"
          @click="move(index, 1)"
        />
        <Button
          variant="ghost"
          color="ruby"
          :label="t('K_PROMOTORA.STUDIO.REMOVE')"
          :disabled="!editable"
          @click="form.mediaIds.splice(index, 1)"
        />
      </div>
      <img
        v-if="preview && previewType.startsWith('image/')"
        :src="preview"
        :alt="t('K_PROMOTORA.STUDIO.PREVIEW')"
        class="max-h-96 w-full object-contain"
      />
      <video
        v-else-if="preview"
        :src="preview"
        controls
        preload="metadata"
        class="max-h-96 w-full"
      />
      <a
        v-if="preview"
        :href="preview"
        :download="`creative-${form.mediaIds[selectedIndex]}.${previewType === 'video/mp4' ? 'mp4' : 'png'}`"
        class="text-sm text-n-blue-11"
        >{{ t('K_PROMOTORA.STUDIO.EXPORT') }}
      </a>
    </section>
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
        <span>{{ t('K_PROMOTORA.STUDIO.REVIEWED') }}</span>
      </label>
      <Input
        v-model="plannedAt"
        type="datetime-local"
        :label="t('K_PROMOTORA.STUDIO.PLANNED')"
      />
      <Input
        v-model="reference"
        type="url"
        :label="t('K_PROMOTORA.STUDIO.PUBLICATION')"
      />
      <div class="flex flex-wrap gap-2">
        <Button
          :disabled="!editable"
          :label="t('K_PROMOTORA.MESSAGES.SAVE')"
          @click="prepare('save')"
        />
        <Button
          v-for="action in ['approve', 'plan', 'published']"
          :key="action"
          variant="faded"
          color="slate"
          :label="t(`K_PROMOTORA.STUDIO.ACTIONS.${action}`)"
          :disabled="
            busy ||
            dirty ||
            !detail ||
            !reviewed ||
            !canChangeNative(
              action === 'approve' ? 'marketing:approve' : 'marketing:publish'
            )
          "
          @click="prepare(action)"
        />
      </div>
    </section>
    <HubCommandSubmission
      v-if="command"
      :key="command.id"
      :account-id="account"
      :command="command"
      return-route="k_promotora_studio"
    />
  </MarketingPage>
</template>
