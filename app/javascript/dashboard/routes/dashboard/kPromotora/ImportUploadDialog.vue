<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useDropZone } from '@vueuse/core';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Banner from 'dashboard/components-next/banner/Banner.vue';
import { formatBytes } from 'shared/helpers/FileHelper';

const props = defineProps({ show: Boolean, busy: Boolean });
const emit = defineEmits(['close', 'upload']);
const { t } = useI18n();
const dialog = ref(null);
const dropZone = ref(null);
const input = ref(null);
const file = ref(null);
const error = ref('');
const MAX_BYTES = 10 * 1024 * 1024;
function selectFile(selected) {
  if (props.busy) return;
  file.value = null;
  error.value = '';
  if (!selected) return;
  if (selected.size > MAX_BYTES) {
    error.value = 'K_PROMOTORA.IMPORTS.TOO_LARGE';
    return;
  }
  if (!selected.size || !selected.name.toLowerCase().endsWith('.csv')) {
    error.value = 'K_PROMOTORA.IMPORTS.INVALID_FILE';
    return;
  }
  file.value = selected;
}
const { isOverDropZone } = useDropZone(dropZone, {
  multiple: false,
  preventDefaultForUnhandled: true,
  onDrop: files => selectFile(files?.[0]),
});
function removeFile() {
  file.value = null;
  if (input.value) input.value.value = '';
}
watch(
  () => props.show,
  show => {
    if (show) dialog.value?.open();
    else {
      dialog.value?.close();
      removeFile();
      error.value = '';
    }
  }
);
</script>

<template>
  <Dialog
    ref="dialog"
    width="2xl"
    overflow-y-auto
    :title="t('K_PROMOTORA.IMPORTS.NEW')"
    :confirm-button-label="t('K_PROMOTORA.IMPORTS.VALIDATE')"
    :cancel-button-label="t('K_PROMOTORA.COMMAND.CLOSE')"
    :disable-confirm-button="busy || !file"
    :disable-close="busy"
    :is-loading="busy"
    @close="emit('close')"
    @confirm="file && emit('upload', file)"
  >
    <div class="flex flex-col gap-5">
      <p class="mb-0 text-body-main text-n-slate-11">
        {{ t('K_PROMOTORA.IMPORTS.UPLOAD_HELP') }}
      </p>
      <div class="flex flex-col gap-3">
        <label for="kp-leads-csv" class="text-heading-3 text-n-slate-12">
          {{ t('K_PROMOTORA.IMPORTS.FILE') }}
        </label>
        <div
          ref="dropZone"
          class="rounded-xl border border-dashed transition-colors focus-within:ring-2 focus-within:ring-n-brand"
          :class="
            isOverDropZone
              ? 'border-n-brand bg-n-blue-2'
              : 'border-n-strong bg-n-alpha-1'
          "
        >
          <input
            id="kp-leads-csv"
            ref="input"
            type="file"
            accept=".csv,text/csv"
            class="sr-only"
            :disabled="busy"
            @change="selectFile($event.target.files[0])"
          />
          <div v-if="file" class="flex items-center gap-3 p-4">
            <Icon
              icon="i-lucide-file-text"
              class="size-6 shrink-0 text-n-slate-11"
            />
            <div class="flex min-w-0 flex-1 flex-col gap-1">
              <span class="truncate text-heading-3 text-n-slate-12">{{
                file.name
              }}</span>
              <span class="text-label-small text-n-slate-11">{{
                formatBytes(file.size)
              }}</span>
            </div>
            <Button
              icon="i-lucide-x"
              size="sm"
              variant="ghost"
              color="slate"
              :aria-label="t('K_PROMOTORA.IMPORTS.REMOVE_FILE')"
              :disabled="busy"
              @click="removeFile"
            />
          </div>
          <label
            v-else
            for="kp-leads-csv"
            class="flex cursor-pointer flex-col items-center gap-2 px-4 py-8 text-center"
          >
            <Icon icon="i-lucide-upload" class="mb-1 size-6 text-n-slate-10" />
            <span class="text-body-main text-n-slate-12">{{
              t('K_PROMOTORA.IMPORTS.CHOOSE_FILE')
            }}</span>
            <span class="text-label-small text-n-slate-11">{{
              t('K_PROMOTORA.IMPORTS.FILE_LIMIT')
            }}</span>
          </label>
        </div>
        <p v-if="error" role="alert" class="text-label-small text-n-ruby-11">
          {{ t(error) }}
        </p>
      </div>
      <Banner>{{ t('K_PROMOTORA.IMPORTS.PREVIEW_NOTICE') }}</Banner>
    </div>
  </Dialog>
</template>
