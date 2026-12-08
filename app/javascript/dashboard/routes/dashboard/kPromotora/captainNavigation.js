export function captainNavigation(t, scopedRoute) {
  const sections = [
    ['OVERVIEW', 'k_promotora_captain', {}],
    ['CAMPAIGNS', 'k_promotora_workspace', { resource: 'marketing' }],
    ['CONTENT', 'k_promotora_studio', {}],
    ['RESULTS', 'k_promotora_efficiency', {}],
    ['SETTINGS', 'settings_integrations_k_promotora_meta', {}],
  ];
  return {
    name: 'K Promotora Captain',
    icon: 'i-lucide-bot',
    label: t('K_PROMOTORA.AGENT.MENU'),
    children: sections.map(([key, name, params]) => ({
      name: `K Promotora Captain ${key}`,
      label: t(`K_PROMOTORA.AGENT.${key}`),
      to: scopedRoute(name, params),
    })),
  };
}
