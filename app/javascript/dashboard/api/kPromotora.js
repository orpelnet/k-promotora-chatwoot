/* global axios */

export default {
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
};
