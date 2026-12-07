<script setup>
import { useI18n } from 'vue-i18n';
import { useAccount } from 'dashboard/composables/useAccount';
import Button from 'dashboard/components-next/button/Button.vue';
const { t } = useI18n();
const { accountId } = useAccount();
</script>

<template>
  <article
    class="flex flex-col gap-3 p-4 m-px outline outline-n-container outline-1 bg-n-card rounded-xl"
  >
    <span class="i-lucide-megaphone size-10 text-n-slate-12" />
    <h2 class="text-lg text-n-slate-12">{{ t('K_PROMOTORA.META.TITLE') }}</h2>
    <p class="text-sm text-n-slate-11">{{ t('K_PROMOTORA.META.CARD_HELP') }}</p>
    <router-link
      :to="{
        name: 'settings_integrations_k_promotora_meta',
        params: { accountId },
      }"
    >
      <Button :label="t('K_PROMOTORA.META.CONFIGURE')" />
    </router-link>
  </article>
</template>
