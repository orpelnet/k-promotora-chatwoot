<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import Banner from 'dashboard/components-next/banner/Banner.vue';
import MarketingPage from './MarketingPage.vue';
import MarketingLaunches from './MarketingLaunches.vue';
const route = useRoute();
const router = useRouter();
const { t } = useI18n();
const state = ref(null);
const busy = ref(false);
const error = ref('');
let generation = 0;
async function load() {
  generation += 1;
  const current = generation;
  busy.value = true;
  state.value = null;
  error.value = '';
  try {
    const { data } = await api.searchWorkspace(
      route.params.accountId,
      'marketing',
      {}
    );
    if (current === generation) state.value = data;
  } catch {
    if (current === generation) error.value = 'K_PROMOTORA.UNAVAILABLE';
  } finally {
    if (current === generation) busy.value = false;
  }
}
function campaigns(id = null) {
  router.push({
    name: 'k_promotora_workspace',
    params: { accountId: route.params.accountId, resource: 'marketing' },
    ...(id ? { query: { campaign: id } } : {}),
  });
}
watch(() => route.params.accountId, load, { immediate: true });
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <MarketingPage
    :title="t('K_PROMOTORA.AGENT.TITLE')"
    :description="t('K_PROMOTORA.AGENT.HELP')"
    :busy="busy"
    :ready="Boolean(state)"
    :error="error"
    @refresh="load"
  >
    <template v-if="state">
      <Banner>{{ t('K_PROMOTORA.AGENT.PREPARATION') }}</Banner>
      <div class="grid gap-4 md:grid-cols-3">
        <article
          class="flex flex-col gap-3 rounded-xl border border-n-weak p-5"
        >
          <span class="i-lucide-megaphone size-6 text-n-slate-11" />
          <h2 class="text-heading-3 text-n-slate-12">
            {{ t('K_PROMOTORA.AGENT.CAMPAIGNS') }}
          </h2>
          <p class="mb-0 text-sm text-n-slate-11">
            {{ t('K_PROMOTORA.AGENT.CAMPAIGNS_HELP') }}
          </p>
          <Button
            class="self-start mt-auto"
            size="sm"
            variant="faded"
            color="slate"
            :label="t('K_PROMOTORA.AGENT.OPEN_CAMPAIGNS')"
            @click="campaigns()"
          />
        </article>
        <article
          class="flex flex-col gap-3 rounded-xl border border-n-weak p-5"
        >
          <span class="i-lucide-image size-6 text-n-slate-11" />
          <h2 class="text-heading-3 text-n-slate-12">
            {{ t('K_PROMOTORA.AGENT.CONTENT') }}
          </h2>
          <p class="mb-0 text-sm text-n-slate-11">
            {{ t('K_PROMOTORA.AGENT.CONTENT_HELP') }}
          </p>
          <router-link
            class="self-start mt-auto"
            :to="{
              name: 'k_promotora_studio',
              params: { accountId: route.params.accountId },
            }"
          >
            <Button
              size="sm"
              variant="faded"
              color="slate"
              :label="t('K_PROMOTORA.AGENT.OPEN_CONTENT')"
            />
          </router-link>
        </article>
        <article
          class="flex flex-col gap-3 rounded-xl border border-n-weak p-5"
        >
          <span
            class="i-lucide-chart-no-axes-combined size-6 text-n-slate-11"
          />
          <h2 class="text-heading-3 text-n-slate-12">
            {{ t('K_PROMOTORA.AGENT.RESULTS') }}
          </h2>
          <p class="mb-0 text-sm text-n-slate-11">
            {{ t('K_PROMOTORA.AGENT.RESULTS_HELP') }}
          </p>
          <router-link
            class="self-start mt-auto"
            :to="{
              name: 'k_promotora_efficiency',
              params: { accountId: route.params.accountId },
            }"
          >
            <Button
              size="sm"
              variant="faded"
              color="slate"
              :label="t('K_PROMOTORA.AGENT.OPEN_RESULTS')"
            />
          </router-link>
        </article>
      </div>
      <div
        class="flex flex-wrap items-center justify-between gap-3 border-b border-n-weak py-4"
      >
        <div class="flex flex-col gap-1">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ t('K_PROMOTORA.META.TITLE') }}
          </h2>
          <p class="mb-0 text-sm text-n-slate-11">
            {{
              t(
                state.meta?.connection?.verified
                  ? 'K_PROMOTORA.META.VERIFIED'
                  : state.meta?.connection
                    ? 'K_PROMOTORA.META.CONFIGURED'
                    : 'K_PROMOTORA.META.NOT_CONFIGURED'
              )
            }}
          </p>
        </div>
        <router-link
          :to="{
            name: 'settings_integrations_k_promotora_meta',
            params: { accountId: route.params.accountId },
          }"
        >
          <Button
            size="sm"
            variant="faded"
            color="slate"
            icon="i-lucide-settings-2"
            :label="t('K_PROMOTORA.META.CONFIGURE')"
          />
        </router-link>
      </div>
      <MarketingLaunches
        :launches="state.launches ?? []"
        :busy="busy"
        @open="campaigns"
      />
      <p v-if="!state.launches?.length" class="text-sm text-n-slate-11">
        {{ t('K_PROMOTORA.AGENT.NO_LAUNCHES') }}
      </p>
    </template>
  </MarketingPage>
</template>
