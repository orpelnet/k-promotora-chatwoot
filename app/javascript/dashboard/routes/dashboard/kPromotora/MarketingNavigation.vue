<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import { marketingTabs, marketingDestination } from './marketingNavigation';
const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const tabs = computed(() => marketingTabs(t));
const active = computed(() =>
  Math.max(
    0,
    tabs.value.findIndex(tab => tab.value === route.name)
  )
);
function navigate(tab) {
  const destination = marketingDestination(tab.value, route.params.accountId);
  if (destination) router.push(destination);
}
</script>

<template>
  <nav
    class="min-w-0 max-w-full overflow-x-auto"
    :aria-label="t('K_PROMOTORA.WORKSPACE.TITLES.marketing')"
  >
    <TabBar :tabs="tabs" :initial-active-tab="active" @tab-changed="navigate" />
  </nav>
</template>
