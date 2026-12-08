export const marketingSections = [
  {
    key: 'AGENT',
    value: 'k_promotora_captain',
    icon: 'i-lucide-bot',
    params: {},
  },
  {
    key: 'ADS',
    value: 'k_promotora_workspace',
    icon: 'i-lucide-megaphone',
    params: { resource: 'marketing' },
  },
  {
    key: 'MESSAGES',
    value: 'k_promotora_messages',
    icon: 'i-lucide-message-circle',
    params: {},
  },
  { key: 'CORE', value: 'k_promotora_core', icon: 'i-lucide-mail', params: {} },
  {
    key: 'STUDIO',
    value: 'k_promotora_studio',
    icon: 'i-lucide-calendar-days',
    params: {},
  },
  {
    key: 'EFFICIENCY',
    value: 'k_promotora_efficiency',
    icon: 'i-lucide-chart-no-axes-combined',
    params: {},
  },
];
export const marketingTabs = t =>
  marketingSections.map(section => ({
    ...section,
    label: t(`K_PROMOTORA.MARKETING_NAV.${section.key}`),
  }));
export const marketingDestination = (name, accountId) => {
  const section = marketingSections.find(item => item.value === name);
  return section ? { name, params: { accountId, ...section.params } } : null;
};
