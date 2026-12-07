<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  accountId: { type: String, required: true },
  detail: { type: Object, required: true },
  disabled: { type: Boolean, default: false },
  dirty: { type: Boolean, default: false },
});
const emit = defineEmits(['review']);
const { t } = useI18n();
const { canChangeNative } = useKPromotoraAccess();
const MAX_FILE_BYTES = 4200000;
const file = ref(null);
const source = ref('');
const rights = ref(false);
const visual = ref(false);
const commercial = ref(false);
const reason = ref('');
const error = ref('');
const busy = ref(false);
const assets = ref([]);
const next = ref(null);
const selected = ref(null);
const preview = ref('');
const previewLoaded = ref(false);
let requestVersion = 0;
let uploadId;
const writable = computed(
  () =>
    !props.disabled &&
    !props.dirty &&
    !busy.value &&
    props.detail.editable &&
    (canChangeNative('marketing:edit') || canChangeNative('marketing:approve'))
);
const canApprove = computed(
  () =>
    writable.value &&
    canChangeNative('marketing:approve') &&
    !file.value &&
    props.detail.approval?.launchReady !== false &&
    !props.detail.blockers?.length &&
    props.detail.approval?.packageHash &&
    preview.value &&
    previewLoaded.value &&
    selected.value?.id === props.detail.brief.assetId &&
    rights.value &&
    visual.value &&
    commercial.value &&
    source.value.trim() &&
    reason.value.trim().length >= 10
);
function clearPreview() {
  if (preview.value) URL.revokeObjectURL(preview.value);
  preview.value = '';
  previewLoaded.value = false;
  rights.value = false;
  visual.value = false;
  commercial.value = false;
}
function failure(value) {
  if (value.response?.status === 403) return 'K_PROMOTORA.FORBIDDEN';
  if (value.response?.status === 409) return 'K_PROMOTORA.WORKSPACE.CHANGED';
  if (value.response?.status === 422) return 'K_PROMOTORA.CREATIVES.INVALID';
  return 'K_PROMOTORA.UNAVAILABLE';
}
async function show(asset) {
  if (busy.value || props.disabled) return;
  requestVersion += 1;
  const version = requestVersion;
  clearPreview();
  selected.value = asset;
  source.value = asset?.source_reference ?? '';
  if (!asset) return;
  busy.value = true;
  error.value = '';
  try {
    const { data } = await api.creativeMedia(
      props.accountId,
      props.detail.id,
      asset.id
    );
    const bytes = await data.arrayBuffer();
    const digest = await crypto.subtle.digest('SHA-256', bytes);
    const checksum = Array.from(new Uint8Array(digest), value =>
      value.toString(16).padStart(2, '0')
    ).join('');
    if (
      checksum !== asset.checksum ||
      bytes.byteLength > MAX_FILE_BYTES ||
      !['image/png', 'image/jpeg'].includes(data.type)
    )
      throw Object.assign(new Error('CREATIVE_INVALID'), {
        response: { status: 422 },
      });
    if (version === requestVersion) preview.value = URL.createObjectURL(data);
  } catch (cause) {
    if (version === requestVersion) error.value = failure(cause);
  } finally {
    if (version === requestVersion) busy.value = false;
  }
}
watch(
  [() => props.accountId, () => props.detail],
  () => {
    requestVersion += 1;
    busy.value = false;
    clearPreview();
    assets.value = props.detail.assets ?? [];
    next.value = props.detail.libraryNext ?? null;
    file.value = null;
    reason.value = '';
    source.value = '';
    error.value = '';
    show(props.detail.approval?.selectedAsset ?? null);
  },
  { immediate: true }
);
watch(
  () => props.dirty,
  () => {
    rights.value = false;
    visual.value = false;
    commercial.value = false;
  }
);
function download() {
  if (!preview.value || !selected.value) return;
  const link = document.createElement('a');
  link.href = preview.value;
  link.download =
    selected.value.mime === 'image/png' ? 'creative.png' : 'creative.jpg';
  link.click();
}
function previewFailed() {
  clearPreview();
  error.value = 'K_PROMOTORA.CREATIVES.INVALID';
}
function choose(event) {
  file.value = event.target.files?.[0] ?? null;
  uploadId = crypto.randomUUID();
  rights.value = false;
  error.value = '';
  if (
    file.value &&
    (file.value.size > MAX_FILE_BYTES ||
      !['image/png', 'image/jpeg'].includes(file.value.type))
  ) {
    file.value = null;
    error.value = 'K_PROMOTORA.CREATIVES.INVALID';
  }
}
function emitReview(action, input) {
  if (!writable.value || reason.value.trim().length < 10) return;
  emit('review', {
    action,
    target: props.detail.id,
    input: { version: props.detail.version, ...input },
    reason: reason.value.trim(),
  });
}
async function upload() {
  if (
    !writable.value ||
    !canChangeNative('marketing:edit') ||
    !file.value ||
    !rights.value ||
    !source.value.trim() ||
    reason.value.trim().length < 10
  )
    return;
  requestVersion += 1;
  const version = requestVersion;
  busy.value = true;
  error.value = '';
  try {
    const base64 = await new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(String(reader.result).split(',')[1]);
      reader.onerror = reject;
      reader.readAsDataURL(file.value);
    });
    if (version !== requestVersion) return;
    const { data } = await api.creativeUpload(
      props.accountId,
      props.detail.id,
      {
        id: uploadId,
        version: props.detail.version,
        base64,
        sourceReference: source.value.trim(),
        rightsConfirmed: rights.value,
      }
    );
    if (version !== requestVersion) return;
    busy.value = false;
    emitReview('marketing.asset.attach', {
      uploadId: data.id,
      checksum: data.checksum,
    });
  } catch (cause) {
    if (version === requestVersion) error.value = failure(cause);
  } finally {
    if (version === requestVersion) busy.value = false;
  }
}
async function more() {
  if (busy.value || !next.value || props.disabled) return;
  requestVersion += 1;
  const version = requestVersion;
  busy.value = true;
  try {
    const { data } = await api.creativeLibrary(
      props.accountId,
      props.detail.id,
      next.value
    );
    if (version === requestVersion) {
      assets.value = data.assets;
      next.value = data.next;
    }
  } catch (cause) {
    if (version === requestVersion) error.value = failure(cause);
  } finally {
    if (version === requestVersion) busy.value = false;
  }
}
function approve() {
  if (!canApprove.value) return;
  emitReview('marketing.approve', {
    packageHash: props.detail.approval.packageHash,
    visualReviewed: visual.value,
    commercialReviewed: commercial.value,
    rightsConfirmed: rights.value,
    sourceReference: source.value.trim(),
  });
}
onBeforeUnmount(() => {
  requestVersion += 1;
  clearPreview();
});
</script>

<template>
  <section class="flex flex-col gap-4 rounded-xl border border-n-weak p-5">
    <h2 class="text-lg font-medium text-n-slate-12">
      {{ t('K_PROMOTORA.CREATIVES.TITLE') }}
    </h2>
    <p class="text-sm text-n-slate-11">{{ t('K_PROMOTORA.CREATIVES.HELP') }}</p>
    <p v-if="dirty" role="status" class="text-sm text-n-amber-11">
      {{ t('K_PROMOTORA.CREATIVES.UNSAVED') }}
    </p>
    <p v-if="busy" role="status">{{ t('K_PROMOTORA.IMPORTS.LOADING') }}</p>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <div class="flex flex-wrap gap-2">
      <Button
        v-for="asset in assets"
        :key="asset.id"
        :disabled="busy || disabled"
        :label="`${asset.width} × ${asset.height} · ${asset.checksum.slice(0, 10)}`"
        @click="show(asset)"
      />
      <Button
        v-if="next"
        :disabled="busy || disabled"
        :label="t('K_PROMOTORA.HUB.NEXT')"
        @click="more"
      />
    </div>
    <template v-if="preview">
      <img
        :src="preview"
        :alt="t('K_PROMOTORA.CREATIVES.PREVIEW')"
        class="w-full max-w-lg rounded-lg object-contain"
        @load="previewLoaded = $event.target.src === preview"
        @error="previewFailed"
      />
      <Button :label="t('K_PROMOTORA.CREATIVES.DOWNLOAD')" @click="download" />
      <p class="text-sm text-n-slate-12">{{ detail.brief.title }}</p>
      <p class="whitespace-pre-wrap text-sm text-n-slate-12">
        {{ detail.brief.copy }}
      </p>
      <p class="break-words text-sm text-n-slate-11">
        {{ detail.brief.source?.reference }} ·
        {{ detail.brief.source?.expiresAt }}
      </p>
      <ul class="text-sm text-n-slate-11">
        <li v-for="fact in detail.brief.source?.facts" :key="fact">
          {{ fact }}
        </li>
      </ul>
      <Button
        v-if="
          canChangeNative('marketing:edit') &&
          selected.id !== detail.brief.assetId
        "
        :disabled="!writable || reason.trim().length < 10"
        :label="t('K_PROMOTORA.CREATIVES.SELECT')"
        @click="
          emitReview('marketing.asset.select', {
            assetId: selected.id,
            checksum: selected.checksum,
          })
        "
      />
    </template>
    <p v-if="file" class="text-sm text-n-amber-11">
      {{ t('K_PROMOTORA.CREATIVES.ATTACH_FIRST') }}
    </p>
    <template v-if="canChangeNative('marketing:edit')">
      <label for="creative-file">{{ t('K_PROMOTORA.CREATIVES.FILE') }}</label>
      <input
        id="creative-file"
        type="file"
        accept="image/png,image/jpeg"
        :disabled="!writable"
        @change="choose"
      />
    </template>
    <label for="creative-source">{{ t('K_PROMOTORA.CREATIVES.SOURCE') }}</label>
    <input
      id="creative-source"
      v-model="source"
      type="text"
      maxlength="500"
      :disabled="!writable"
    />
    <div class="flex items-center gap-2">
      <input
        id="creative-rights"
        v-model="rights"
        type="checkbox"
        data-test="rights"
        :disabled="!writable"
      /><label for="creative-rights">{{
        t('K_PROMOTORA.CREATIVES.RIGHTS')
      }}</label>
    </div>
    <label for="creative-reason">{{ t('K_PROMOTORA.COMMAND.REASON') }}</label>
    <input
      id="creative-reason"
      v-model="reason"
      type="text"
      minlength="10"
      maxlength="300"
      :disabled="!writable"
    />
    <Button
      v-if="canChangeNative('marketing:edit')"
      :disabled="
        !writable ||
        !file ||
        !rights ||
        !source.trim() ||
        reason.trim().length < 10
      "
      :label="t('K_PROMOTORA.CREATIVES.UPLOAD')"
      @click="upload"
    />
    <template v-if="canChangeNative('marketing:approve')">
      <p v-if="!detail.approval?.packageHash" class="text-sm text-n-amber-11">
        {{ t('K_PROMOTORA.CREATIVES.APPROVAL_PENDING') }}
      </p>
      <p v-if="detail.approval?.matchesApproval" class="text-sm text-n-teal-11">
        {{ t('K_PROMOTORA.CREATIVES.APPROVED') }}
      </p>
      <div class="flex items-center gap-2">
        <input
          id="creative-visual"
          v-model="visual"
          type="checkbox"
          data-test="visual"
          :disabled="!writable || !previewLoaded"
        /><label for="creative-visual">{{
          t('K_PROMOTORA.CREATIVES.VISUAL')
        }}</label>
      </div>
      <div class="flex items-center gap-2">
        <input
          id="creative-commercial"
          v-model="commercial"
          type="checkbox"
          data-test="commercial"
          :disabled="!writable || !previewLoaded"
        /><label for="creative-commercial">{{
          t('K_PROMOTORA.CREATIVES.COMMERCIAL')
        }}</label>
      </div>
      <Button
        :disabled="!canApprove"
        :label="t('K_PROMOTORA.CREATIVES.APPROVE')"
        @click="approve"
      />
    </template>
  </section>
</template>
