import { frontendURL } from 'dashboard/helper/URLHelper';
import MarketingEfficiency from './MarketingEfficiency.vue';
import ContentStudio from './ContentStudio.vue';
import CoreCampaigns from './CoreCampaigns.vue';
import MarketingMessages from './MarketingMessages.vue';
import Captain from './Captain.vue';
import Overview from './Overview.vue';
import Hub from './Hub.vue';
import Imports from './Imports.vue';
import Workspace from './Workspace.vue';
import HubConfirmation from './HubConfirmation.vue';

export const routes = [
  {
    path: frontendURL('accounts/:accountId/k-promotora/captain'),
    name: 'k_promotora_captain',
    component: Captain,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/efficiency'),
    name: 'k_promotora_efficiency',
    component: MarketingEfficiency,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/content-studio'),
    name: 'k_promotora_studio',
    component: ContentStudio,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/core-campaigns'),
    name: 'k_promotora_core',
    component: CoreCampaigns,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
  {
    path: frontendURL('accounts/:accountId/k-promotora/messages'),
    name: 'k_promotora_messages',
    component: MarketingMessages,
    meta: { permissions: ['administrator', 'agent', 'custom_role'] },
  },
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
