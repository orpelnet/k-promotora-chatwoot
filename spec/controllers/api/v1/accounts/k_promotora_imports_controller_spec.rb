require 'rails_helper'

RSpec.describe 'K Promotora operational CSV API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:client) { instance_double(KPromotora::ImportClient) }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/k_promotora/imports" }
  let(:csv) { "kind,cpf\r\nlead,00012345678\r\n" }

  before do
    allow(KPromotora::ImportClient).to receive(:new).and_return(client)
  end

  it 'rejects unauthenticated and cross-account uploads before forwarding CSV' do
    post endpoint, params: csv, headers: { 'CONTENT_TYPE' => 'text/csv' }
    expect(response).to have_http_status(:unauthorized)
    outsider = create(:user, account: create(:account), role: :administrator)
    post endpoint, params: csv, headers: outsider.create_new_auth_token.merge('CONTENT_TYPE' => 'text/csv')
    expect(response).to have_http_status(:unauthorized)
    expect(KPromotora::ImportClient).not_to have_received(:new)
  end

  it 'forwards exact CSV under the authenticated actor and preserves backend denial' do
    allow(client).to receive(:preview).with(csv).and_return({ 'id' => SecureRandom.uuid, 'status' => 'preview' })
    post endpoint, params: csv, headers: agent.create_new_auth_token.merge('CONTENT_TYPE' => 'text/csv; charset=utf-8')
    expect(response).to have_http_status(:success)
    expect(KPromotora::ImportClient).to have_received(:new).with(account: account, user: agent)
    allow(client).to receive(:index).and_raise(KPromotora::Client::Forbidden)
    get endpoint, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:forbidden)
  end

  it 'rejects JSON and oversized uploads before the private request' do
    allow(client).to receive(:preview)
    post endpoint, params: { csv: csv }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    post endpoint, params: 'a' * (KPromotora::ImportClient::MAX_CSV_BYTES + 1),
                   headers: agent.create_new_auth_token.merge('CONTENT_TYPE' => 'text/csv')
    expect(response).to have_http_status(:unprocessable_entity)
    expect(client).not_to have_received(:preview)
  end

  it 'keeps list and detail scoped to the current account without permitting lead editing' do
    id = SecureRandom.uuid
    allow(client).to receive(:index).and_return({ 'enabled' => true, 'batches' => [] })
    allow(client).to receive(:detail).with(id).and_return({ 'id' => id })
    get endpoint, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
    get "#{endpoint}/#{id}", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:detail).with(id)
  end
end
