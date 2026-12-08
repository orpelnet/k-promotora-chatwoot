<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useKPromotoraAccess } from 'dashboard/composables/useKPromotoraAccess';
import api from 'dashboard/api/kPromotora';
import Button from 'dashboard/components-next/button/Button.vue';
import ProposalDetail from './ProposalDetail.vue';

const props = defineProps({
  conversationId: { type: [String, Number], required: true },
});
const { t } = useI18n();
const accountId = useMapGetter('getCurrentAccountId');
const { canReadConversation } = useKPromotoraAccess();
const journeys = ref([]);
const loading = ref(false);
const unavailable = ref(false);
const expanded = ref(null);
const truncated = ref(false);
let requestVersion = 0;

async function load() {
  requestVersion += 1;
  const version = requestVersion;
  journeys.value = [];
  expanded.value = null;
  unavailable.value = false;
  loading.value = false;
  if (!canReadConversation.value) return;
  loading.value = true;
  try {
    const { data } = await api.conversation(
      accountId.value,
      props.conversationId
    );
    if (version === requestVersion) {
      journeys.value = data.journeys;
      truncated.value = data.truncated === true;
    }
  } catch {
    if (version === requestVersion) unavailable.value = true;
  } finally {
    if (version === requestVersion) loading.value = false;
  }
}

watch([accountId, () => props.conversationId, canReadConversation], load, {
  immediate: true,
});
</script>

<template>
  <section
    v-if="canReadConversation"
    class="mx-2 my-3 rounded-xl border border-n-weak p-4"
  >
    <div class="flex items-center justify-between gap-2">
      <h3 class="text-sm font-medium text-n-slate-12">
        {{ t('K_PROMOTORA.TITLE') }}
      </h3>
      <Button
        icon="i-lucide-refresh-cw"
        :label="t('K_PROMOTORA.REFRESH')"
        size="xs"
        ghost
        :disabled="loading"
        @click="load"
      />
    </div>
    <p v-if="unavailable" role="alert" class="mt-3 text-sm text-n-ruby-11">
      {{ t('K_PROMOTORA.UNAVAILABLE') }}
    </p>
    <p
      v-else-if="!loading && !journeys.length"
      class="mt-3 text-sm text-n-slate-11"
    >
      {{ t('K_PROMOTORA.NO_LINKED_JOURNEY') }}
    </p>
    <ul v-else class="flex flex-col gap-3 mt-3 list-none">
      <li
        v-for="journey in journeys"
        :key="`${journey.source}-${journey.id}`"
        class="text-sm text-n-slate-11"
      >
        <span class="font-medium text-n-slate-12">{{
          [journey.partner_name, journey.product.toUpperCase()]
            .filter(Boolean)
            .join(' · ')
        }}</span>
        <span class="ms-2">{{ journey.state }}</span>
        <p v-if="journey.operation_id" class="mt-1 break-words">
          {{ t('K_PROMOTORA.OPERATION', { id: journey.operation_id }) }}
        </p>
        <Button
          v-if="journey.source === 'worker'"
          type="button"
          :label="t('K_PROMOTORA.PROPOSAL.DETAILS')"
          size="xs"
          ghost
          @click="expanded = expanded === journey.id ? null : journey.id"
        />
        <RouterLink
          v-if="journey.source === 'worker'"
          :to="{
            name: 'k_promotora_workspace',
            params: { accountId, resource: 'proposals' },
            query: { proposal: journey.id },
          }"
          class="block mt-2 text-n-blue-11"
        >
          {{ t('K_PROMOTORA.PIVOT.OPEN_PROPOSALS') }}
        </RouterLink>
        <ProposalDetail
          v-if="expanded === journey.id && journey.source === 'worker'"
          :operation-id="journey.id"
          :conversation-id="conversationId"
        />
      </li>
    </ul>
    <p v-if="truncated" class="mt-2 text-sm text-n-amber-11">
      {{ t('K_PROMOTORA.PIVOT.MORE_PROPOSALS') }}
    </p>
  </section>
</template>
