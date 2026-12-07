/* global axios */

export default {
  contentUpload(account, native_input) {
    return axios.post(
      `/api/v1/accounts/${account}/k_promotora/content/uploads`,
      { native_input },
      { timeout: 65000 }
    );
  },
  contentMedia(account, id) {
    return axios.get(
      `/api/v1/accounts/${account}/k_promotora/content/media/${id}`,
      { responseType: 'blob' }
    );
  },
  messages(account) {
    return axios.get(`/api/v1/accounts/${account}/k_promotora/messages`);
  },
  messageOptions(account, params = {}) {
    return axios.get(
      `/api/v1/accounts/${account}/k_promotora/messages/options`,
      { params }
    );
  },
  saveMessagePlan(account, message_plan) {
    return axios.post(`/api/v1/accounts/${account}/k_promotora/messages`, {
      message_plan,
    });
  },
  applyMessageDecision(account, id, command_id, decision) {
    return axios.post(
      `/api/v1/accounts/${account}/k_promotora/messages/${id}/apply`,
      { command_id, decision }
    );
  },
  pauseMessagePlan(account, id) {
    return axios.post(
      `/api/v1/accounts/${account}/k_promotora/messages/${id}/pause`
    );
  },
  createMessageConsent(account, consent) {
    return axios.post(
      `/api/v1/accounts/${account}/k_promotora/messages/consents`,
      { consent }
    );
  },
  authorizeMessageConsent(account, id, command_id) {
    return axios.post(
      `/api/v1/accounts/${account}/k_promotora/messages/consents/${id}/authorize`,
      { command_id }
    );
  },
  revokeMessageConsent(account, id) {
    return axios.post(
      `/api/v1/accounts/${account}/k_promotora/messages/consents/${id}/revoke`
    );
  },
  creativeUpload(accountId, campaignId, input) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/workspace/marketing/${campaignId}/uploads`,
      { native_input: input }
    );
  },
  creativeLibrary(accountId, campaignId, after = null) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/workspace/marketing/${campaignId}/assets`,
      { params: after ? { after } : {} }
    );
  },
  creativeMedia(accountId, campaignId, assetId) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/workspace/marketing/${campaignId}/media/${assetId}`,
      { responseType: 'blob' }
    );
  },
  workspace(accountId, resource, id = null) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/workspace/${resource}${id ? `/${id}` : ''}`
    );
  },
  searchWorkspace(accountId, resource, input) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/workspace/search/${resource}`,
      { native_input: input }
    );
  },
  prepareWorkspace(accountId, input) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/workspace/drafts`,
      { native_input: input }
    );
  },
  imports(accountId) {
    return axios.get(`/api/v1/accounts/${accountId}/k_promotora/imports`);
  },
  importBatch(accountId, id) {
    return axios.get(`/api/v1/accounts/${accountId}/k_promotora/imports/${id}`);
  },
  previewImport(accountId, file) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/imports`,
      file,
      {
        headers: { 'Content-Type': 'text/csv; charset=utf-8' },
      }
    );
  },
  capabilities(accountId) {
    return axios.get(`/api/v1/accounts/${accountId}/k_promotora/capabilities`);
  },
  overview(accountId, params) {
    return axios.get(`/api/v1/accounts/${accountId}/k_promotora/overview`, {
      params,
    });
  },
  conversation(accountId, conversationId) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/conversations/${conversationId}`
    );
  },
  proposal(accountId, conversationId, id) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/conversations/${conversationId}/proposals/${id}`
    );
  },
  beginSignature(accountId, conversationId, id) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/conversations/${conversationId}/proposals/${id}/signature-checks`,
      {}
    );
  },
  signature(accountId, conversationId, id, checkId, open = false) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/conversations/${conversationId}/proposals/${id}/signature-checks/${checkId}${open ? '/open' : ''}`
    );
  },
  hub(accountId, kind, params) {
    return axios.get(`/api/v1/accounts/${accountId}/k_promotora/hub/${kind}`, {
      params,
    });
  },
  confirmHub(accountId, input) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/hub-confirmations`,
      input
    );
  },
  completeHub(accountId, input) {
    return axios.post(
      `/api/v1/accounts/${accountId}/k_promotora/hub-confirmation-callback`,
      input
    );
  },
  hubCommandStatus(accountId, id) {
    return axios.get(
      `/api/v1/accounts/${accountId}/k_promotora/hub-commands/${id}`
    );
  },
};
