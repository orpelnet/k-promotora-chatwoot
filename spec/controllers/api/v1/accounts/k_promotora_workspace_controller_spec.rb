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
