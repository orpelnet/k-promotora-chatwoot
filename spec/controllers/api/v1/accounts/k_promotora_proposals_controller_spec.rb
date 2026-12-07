require 'rails_helper'

RSpec.describe 'K Promotora proposal details and signing', type: :request do
  let(:account) { create(:account) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:conversation) { create(:conversation, account: account) }
  let(:operation_id) { SecureRandom.uuid }
  let(:check_id) { SecureRandom.uuid }
  let(:client) { instance_double(KPromotora::ProposalClient) }
  let(:path) { "/api/v1/accounts/#{account.id}/k_promotora/conversations/#{conversation.display_id}/proposals/#{operation_id}" }
  let(:signature_path) { "#{path}/signature-checks/#{check_id}" }
  let(:official_url) { "https://formalizacao.presencabank.com.br/pb/#{SecureRandom.uuid}" }

  before do
    allow(KPromotora::ProposalClient).to receive(:new).and_return(client)
    allow(client).to receive(:detail).and_return({ 'operationId' => '12345', 'status' => 'Criada' })
    allow(client).to receive(:begin_signature).and_return({ 'id' => check_id })
    allow(client).to receive(:signature).and_return({ 'state' => 'pending' })
  end

  it 'requires authentication and native conversation visibility before accessing financial details' do
    get path
    expect(response).to have_http_status(:unauthorized)
    get path, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(client).not_to have_received(:detail)
    post "#{path}/signature-checks", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(client).not_to have_received(:begin_signature)
  end

  it 'does not resolve conversations through another account' do
    other = create(:conversation, account: create(:account))
    other_path = path.sub("conversations/#{conversation.display_id}", "conversations/#{other.display_id + 1000}")
    get other_path, headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:not_found)
    expect(client).not_to have_received(:detail)
  end

  it 'uses only the authenticated actor and never caches the detail or signing response' do
    get path, headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.headers['Cache-Control']).to include('no-store')
    expect(response.headers['Referrer-Policy']).to eq('no-referrer')
    expect(KPromotora::ProposalClient).to have_received(:new).with(account: account, user: administrator)
    post "#{path}/signature-checks", params: { subject: 'forged', role: 'administrator' }, headers: administrator.create_new_auth_token
    expect(client).to have_received(:begin_signature).with(conversation.display_id, operation_id)
    get signature_path, headers: administrator.create_new_auth_token
    expect(response.parsed_body).to eq('state' => 'pending')
  end

  it 'preserves revocation, expiry and rate-limit results from the private service' do
    allow(client).to receive(:signature).and_raise(KPromotora::Client::Forbidden)
    get "#{signature_path}/open", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:forbidden)
    allow(client).to receive(:signature).and_raise(KPromotora::Client::Conflict)
    get "#{signature_path}/open", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:conflict)
    allow(client).to receive(:begin_signature).and_raise(KPromotora::Client::RateLimited)
    post "#{path}/signature-checks", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:too_many_requests)
  end

  it 'rechecks the exact operation and ticket before releasing only the official signing URL' do
    allow(client).to receive(:signature).with(conversation.display_id, operation_id, check_id, open: true).and_return({ 'url' => official_url })
    get "#{signature_path}/open", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to eq('url' => official_url)
    %w[https://evil.example/sign http://formalizacao.presencabank.com.br/pb/fake].each do |url|
      allow(client).to receive(:signature).and_return({ 'url' => url })
      get "#{signature_path}/open", headers: administrator.create_new_auth_token
      expect(response).to have_http_status(:service_unavailable)
    end
  end
end
