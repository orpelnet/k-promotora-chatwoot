import { frontendURL } from 'dashboard/helper/URLHelper';
import Overview from './Overview.vue';
import Hub from './Hub.vue';
import Imports from './Imports.vue';
import Workspace from './Workspace.vue';
import HubConfirmation from './HubConfirmation.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/k-promotora/operations/:resource'),
    name: 'k_promotora_workspace',
    component: Workspace,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/imports'),
    name: 'k_promotora_imports',
    component: Imports,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/confirmation'),
    name: 'k_promotora_confirmation',
    component: HubConfirmation,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/hub'),
    name: 'k_promotora_hub',
    component: Hub,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora'),
    name: 'k_promotora_overview',
    component: Overview,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
];
