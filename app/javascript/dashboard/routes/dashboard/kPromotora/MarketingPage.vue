<script setup>
import { computed } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import DetailsPageLayout from 'dashboard/components-next/DetailsPageLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { marketingTabs, marketingDestination } from './marketingNavigation';
const props = defineProps({
  title: { type: String, required: true },
  description: { type: String, default: '' },
  busy: Boolean,
  ready: Boolean,
  error: { type: String, default: '' },
  newLabel: { type: String, default: '' },
});
const emit = defineEmits(['refresh', 'create']);
const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const tabs = computed(() => marketingTabs(t));
const active = computed({
  get: () => route.name ?? 'k_promotora_workspace',
  set: name => {
    const destination = marketingDestination(name, route.params.accountId);
    if (destination) router.push(destination);
  },
});
function back() {
  router.push(
    marketingDestination('k_promotora_workspace', route.params.accountId)
  );
}
</script>

<template>
  <DetailsPageLayout
    v-model:active-tab="active"
    :back-label="t('K_PROMOTORA.WORKSPACE.TITLES.marketing')"
    :is-loading="props.busy && !props.ready"
    :tabs="tabs"
    @back="back"
  >
    <template #header>
      <h1 class="text-heading-1 text-n-slate-12">{{ title }}</h1>
      <p v-if="description" class="mb-0 text-body-main text-n-slate-11">
        {{ description }}
      </p>
    </template>
    <template #actions>
      <Button
        v-if="newLabel"
        icon="i-lucide-plus"
        size="sm"
        :label="newLabel"
        :disabled="busy"
        @click="emit('create')"
      />
      <Button
        icon="i-lucide-refresh-cw"
        size="sm"
        variant="faded"
        color="slate"
        :label="t('K_PROMOTORA.REFRESH')"
        :is-loading="busy"
        @click="emit('refresh')"
      />
    </template>
    <template v-if="error && !ready" #state>
      <div
        role="alert"
        class="flex flex-col items-center gap-4 py-16 text-n-slate-11"
      >
        <p>{{ t(error) }}</p>
        <Button :label="t('K_PROMOTORA.REFRESH')" @click="emit('refresh')" />
      </div>
    </template>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(error) }}
    </p>
    <slot />
  </DetailsPageLayout>
</template>
