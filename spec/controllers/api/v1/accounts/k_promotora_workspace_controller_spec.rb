require 'rails_helper'

RSpec.describe 'K Promotora native workspace API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:client) { instance_double(KPromotora::WorkspaceClient) }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/k_promotora/workspace" }

  before do
    allow(KPromotora::WorkspaceClient).to receive(:new).and_return(client)
  end

  it 'requires membership before reading financial records and never treats native administrator as a financial grant' do
    get "#{endpoint}/leads"
    expect(response).to have_http_status(:unauthorized)
    outsider = create(:user, account: create(:account), role: :administrator)
    get "#{endpoint}/leads", headers: outsider.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(KPromotora::WorkspaceClient).not_to have_received(:new)
    allow(client).to receive(:index).and_raise(KPromotora::Client::Forbidden)
    get "#{endpoint}/operations", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:forbidden)
  end

  it 'forwards only declared correction fields and keeps original identity/consent immutable' do
    allow(client).to receive(:prepare).and_return({ 'command' => { 'id' => SecureRandom.uuid } })
    input = { 'id' => SecureRandom.uuid, 'action' => 'leads.save', 'target' => '12', 'reason' => 'Synthetic reviewed correction',
              'input' => { 'version' => 0, 'baseContentHash' => 'a' * 64,
                           'fields' => { 'telefone' => '11999999999', 'endereco' => { 'numero' => '0002' } } } }
    post "#{endpoint}/drafts", params: { native_input: input.deep_merge('input' => { 'fields' => { 'cpf' => '123', 'consent' => true } }) },
                               headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:prepare).with(input)
  end

  it 'forwards Presenca credentials only inside the protected native input and discards caller-controlled endpoint' do
    allow(client).to receive(:prepare).and_return({ 'command' => { 'id' => SecureRandom.uuid } })
    input = { 'id' => SecureRandom.uuid, 'action' => 'integration.presenca.configure', 'target' => SecureRandom.uuid,
              'reason' => 'Reviewed synthetic connection',
              'input' => { 'version' => 0, 'token' => 'synthetic-api-key', 'tenantId' => 'synthetic-tenant', 'reviewed' => true } }
    payload = input.deep_merge('input' => { 'apiBaseUrl' => 'https://untrusted.example.test' })
    post "#{endpoint}/drafts", params: { native_input: payload }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:prepare).with(input)
    expect(response.body).not_to include('synthetic-api-key')
  end

  it 'preserves explicit consent confirmation, setting false and numeric limits in transient requests' do
    allow(client).to receive(:prepare).and_return({ 'command' => { 'id' => SecureRandom.uuid } })
    input = { 'id' => SecureRandom.uuid, 'action' => 'operations.command', 'target' => 'settings', 'reason' => 'Synthetic reviewed settings',
              'input' => { 'action' => 'configure', 'revision' => 'a' * 64, 'settings' => { 'SALES_SIAPE_ENABLED' => false } } }
    post "#{endpoint}/drafts", params: { native_input: input }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:prepare).with(input)
  end

  it 'preserves marketing budget strings and false source attestations while discarding approval and remote IDs' do
    allow(client).to receive(:prepare).and_return({ 'command' => { 'id' => SecureRandom.uuid } })
    input = { 'id' => SecureRandom.uuid, 'action' => 'marketing.save', 'target' => SecureRandom.uuid, 'reason' => 'Reviewed synthetic marketing',
              'input' => { 'version' => 0, 'brief' => { 'product' => 'clt', 'daily' => '10.01', 'total' => '30.03',
                                                        'source' => { 'active' => false, 'facts' => ['Synthetic fact'] } } } }
    payload = input.deep_merge('input' => { 'brief' => { 'approved_by' => 'forged', 'remote' => { 'campaign' => '123' } } })
    post "#{endpoint}/drafts", params: { native_input: payload }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:prepare).with(input)
  end

  it 'forwards only scoped creative staging data, preserving rights confirmation' do
    allow(client).to receive(:creative_upload).and_return({ 'id' => SecureRandom.uuid, 'checksum' => 'a' * 64 })
    id = SecureRandom.uuid
    input = { 'id' => SecureRandom.uuid, 'version' => 2, 'base64' => Base64.strict_encode64('synthetic bytes'),
              'sourceReference' => 'synthetic:license', 'rightsConfirmed' => true }
    post "#{endpoint}/marketing/#{id}/uploads", params: { native_input: input.merge('project' => 'forged', 'approved' => true) },
                                                headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:creative_upload).with(id, input)
    expect(response.headers['Cache-Control']).to include('no-store')
    post "#{endpoint}/marketing/#{id}/uploads", params: { native_input: ['malformed'] }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'streams validated raster bytes with no public caching and rejects outsiders' do
    id = SecureRandom.uuid
    asset = SecureRandom.uuid
    allow(client).to receive(:creative_media).with(id, asset).and_return({ bytes: 'synthetic raster', mime: 'image/png', checksum: 'a' * 64 })
    get "#{endpoint}/marketing/#{id}/media/#{asset}", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.body).to eq('synthetic raster')
    expect(response.media_type).to eq('image/png')
    expect(response.headers['Cache-Control']).to include('no-store')
    expect(response.headers['X-Content-Type-Options']).to eq('nosniff')
    get "#{endpoint}/marketing/#{id}/media/#{asset}"
    expect(response).to have_http_status(:unauthorized)
  end

  it 'filters the complete sensitive input from operational logs' do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter(
      'native_input' => { 'query' => 'Synthetic customer', 'input' => { 'settings' => { 'PRESENCA_API_KEY' => 'synthetic-key' } } }
    )
    expect(filtered['native_input']).to eq('[FILTERED]')
  end

  it 'keeps failed searches and malformed drafts explicit without returning a success result' do
    allow(client).to receive(:search).and_raise(KPromotora::Client::Unavailable)
    post "#{endpoint}/search/leads", params: { native_input: { query: 'Synthetic' } }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:service_unavailable)
    post "#{endpoint}/drafts", params: { native_input: ['unexpected'] }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end
end
