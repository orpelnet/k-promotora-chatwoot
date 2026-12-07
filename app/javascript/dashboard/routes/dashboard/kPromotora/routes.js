import { frontendURL } from 'dashboard/helper/URLHelper';
import Overview from './Overview.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/k-promotora'),
    name: 'k_promotora_overview',
    component: Overview,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
];
