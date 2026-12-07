<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  record: { type: Object, required: true },
  collection: { type: String, required: true },
  canConfigure: Boolean,
  canPublish: Boolean,
});
const emit = defineEmits(['edit', 'toggle', 'rules', 'route']);
const { t } = useI18n();
const enabled = computed(
  () => props.record.active ?? props.record.homologated ?? props.record.enabled
);
</script>

<template>
  <div class="flex flex-wrap gap-2 mt-3">
    <Button
      v-if="canConfigure && !enabled"
      type="button"
      :label="t('K_PROMOTORA.COMMAND.EDIT')"
      variant="ghost"
      @click="emit('edit')"
    />
    <Button
      v-if="canPublish"
      type="button"
      :label="
        t(
          enabled ? 'K_PROMOTORA.COMMAND.DISABLE' : 'K_PROMOTORA.COMMAND.ENABLE'
        )
      "
      variant="ghost"
      @click="emit('toggle')"
    />
    <Button
      v-if="canPublish && ['products', 'bindings'].includes(collection)"
      type="button"
      :label="t('K_PROMOTORA.COMMAND.ACTIONS.rules_publish')"
      variant="ghost"
      @click="emit('rules')"
    />
    <Button
      v-if="canPublish && collection === 'products'"
      type="button"
      :label="t('K_PROMOTORA.COMMAND.ACTIONS.route_publish')"
      variant="ghost"
      @click="emit('route')"
    />
  </div>
</template>
