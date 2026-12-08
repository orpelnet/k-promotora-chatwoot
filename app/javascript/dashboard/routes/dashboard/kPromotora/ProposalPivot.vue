<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
const props = defineProps({
  proposals: { type: Array, default: () => [] },
  busy: Boolean,
});
const emit = defineEmits(['open']);
const { t, locale } = useI18n();
const partners = computed(() => {
  const values = new Map();
  props.proposals.forEach(proposal =>
    values.set(
      proposal.partner ?? 'presenca',
      proposal.partner_name ?? 'Presença'
    )
  );
  return [...values].map(([code, name]) => ({ code, name }));
});
const requests = computed(() => {
  const values = new Map();
  props.proposals.forEach(proposal => {
    const key = proposal.request_id ?? proposal.id;
    if (!values.has(key))
      values.set(key, {
        id: key,
        name: proposal.customer_name,
        reference: proposal.request_reference ?? proposal.id,
        product: proposal.product,
        proposals: [],
      });
    values.get(key).proposals.push(proposal);
  });
  return [...values.values()];
});
function observed(value) {
  if (!value || !Number.isFinite(Date.parse(value)))
    return t('K_PROMOTORA.NO_DATA');
  return new Intl.DateTimeFormat(locale.value.replace('_', '-'), {
    dateStyle: 'short',
    timeStyle: 'short',
  }).format(new Date(value));
}
</script>

<template>
  <section class="flex min-w-0 flex-col gap-3">
    <p class="text-sm text-n-slate-11">{{ t('K_PROMOTORA.PIVOT.HELP') }}</p>
    <div class="overflow-x-auto rounded-xl border border-n-weak">
      <table class="w-full text-sm text-n-slate-12">
        <thead>
          <tr>
            <th class="min-w-56 p-4 text-start">
              {{ t('K_PROMOTORA.PIVOT.REQUEST') }}
            </th>
            <th
              v-for="partner in partners"
              :key="partner.code"
              class="min-w-64 p-4 text-start"
            >
              {{ partner.name }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="request in requests"
            :key="request.id"
            class="border-t border-n-weak align-top"
          >
            <td class="p-4">
              <p class="mb-1 font-medium">
                {{ request.name || t('K_PROMOTORA.PIVOT.SOLICITATION') }}
              </p>
              <p class="mb-1 break-all text-xs text-n-slate-11">
                {{ request.reference }}
              </p>
              <span>{{ request.product.toUpperCase() }}</span>
            </td>
            <td v-for="partner in partners" :key="partner.code" class="p-4">
              <div class="flex flex-col gap-4">
                <article
                  v-for="proposal in request.proposals.filter(
                    item => (item.partner ?? 'presenca') === partner.code
                  )"
                  :key="proposal.id"
                  class="flex flex-col gap-2"
                >
                  <span class="font-medium">{{
                    t('K_PROMOTORA.PIVOT.PROPOSAL_ID', {
                      id: proposal.remote_id,
                    })
                  }}</span>
                  <span
                    v-if="proposal.account_key?.startsWith('synthetic:')"
                    class="text-xs font-medium text-n-amber-11"
                    >{{ t('K_PROMOTORA.PIVOT.SYNTHETIC') }}</span
                  >
                  <span>{{ proposal.status || t('K_PROMOTORA.NO_DATA') }}</span>
                  <span
                    v-if="proposal.pending_code || proposal.has_pending"
                    class="text-xs text-n-amber-11"
                    >{{ t('K_PROMOTORA.PIVOT.PENDING_REVIEW') }}</span
                  >
                  <span class="text-xs text-n-slate-11">{{
                    t('K_PROMOTORA.PIVOT.OBSERVED', {
                      date: observed(proposal.observed_at),
                    })
                  }}</span>
                  <Button
                    class="self-start"
                    size="sm"
                    variant="faded"
                    color="slate"
                    :label="t('K_PROMOTORA.WORKSPACE.OPEN')"
                    :disabled="busy"
                    @click="emit('open', proposal.id)"
                  />
                </article>
                <span
                  v-if="
                    !request.proposals.some(
                      item => (item.partner ?? 'presenca') === partner.code
                    )
                  "
                  class="text-xs text-n-slate-11"
                  >{{ t('K_PROMOTORA.PIVOT.NOT_IN_PAGE') }}</span
                >
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </section>
</template>
