require 'rails_helper'

RSpec.describe 'K Promotora native commands API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:client) { instance_double(KPromotora::CommandClient) }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/k_promotora" }
  let(:command) do
    { 'id' => SecureRandom.uuid, 'action' => 'partner.create', 'target' => 'synthetic-bank', 'baseRevision' => 0,
      'reason' => 'Verified catalog', 'payload' => { 'code' => 'synthetic-bank', 'name' => 'Bank', 'kind' => 'bank' } }
  end

  before do
    allow(KPromotora::CommandClient).to receive(:new).and_return(client)
  end

  it 'requires an authenticated account member and rejects another account before forwarding credentials' do
    post "#{endpoint}/hub-confirmations", params: { command: command, password: 'synthetic' }, as: :json
    expect(response).to have_http_status(:unauthorized)
    outsider = create(:user, account: create(:account), role: :administrator)
    post "#{endpoint}/hub-confirmations", params: { command: command }, headers: outsider.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(KPromotora::CommandClient).not_to have_received(:new)
  end

  it 'uses the current native actor and leaves financial authorization to the private backend' do
    allow(client).to receive(:confirm).and_raise(KPromotora::Client::Forbidden)
    post "#{endpoint}/hub-confirmations", params: { command: command, username: 'manager', password: 'synthetic' },
                                          headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:forbidden)
    expect(KPromotora::CommandClient).to have_received(:new).with(account: account, user: agent)
  end

  it 'forwards only the command, excluding credentials, browser timestamps and roles' do
    allow(client).to receive(:confirm).and_return({ 'authorizationUrl' => 'https://identity.example.test/authorize' })
    post "#{endpoint}/hub-confirmations", params: { command: command, username: 'manager', password: 'synthetic', otp: '123456',
                                                    confirmedAt: Time.current.to_i, roles: ['hub:publish'] },
                                          headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:confirm).with(command: command)
  end

  it 'preserves the immutable draft reference for native marketing confirmation' do
    command['action'] = 'marketing.asset.attach'
    command['target'] = SecureRandom.uuid
    command['payload'] = { 'draftId' => command['id'] }
    allow(client).to receive(:confirm).and_return({ 'authorizationUrl' => 'https://identity.example.test/authorize' })
    post "#{endpoint}/hub-confirmations", params: { command: command }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:confirm).with(command: command)
  end

  it 'preserves false rule values, arrays and source instants through strong parameters' do
    rule = { 'id' => 'regular', 'name' => 'Regular', 'enabled' => true, 'stage' => 'eligibility', 'field' => 'person.pep',
             'operator' => 'eq', 'value' => false }
    command['action'] = 'rules.publish'
    command['payload'] = { 'scope' => 'product', 'rules' => [rule, rule.merge('id' => 'other', 'operator' => 'in', 'value' => [true, false])],
                           'source' => { 'reference' => 'synthetic', 'observedAt' => '2026-12-06T13:00:00.123Z',
                                         'expiresAt' => '2099-12-07T13:00:00Z' } }
    allow(client).to receive(:confirm).and_return({ 'authorizationUrl' => 'https://identity.example.test/authorize' })
    post "#{endpoint}/hub-confirmations", params: { command: command }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:confirm).with(command: command)
  end

  it 'preserves conflict, unknown command and rate-limit status without reporting success' do
    allow(client).to receive(:complete).and_raise(KPromotora::Client::Conflict)
    post "#{endpoint}/hub-confirmation-callback", params: { state: 'one-use', code: 'synthetic' }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:conflict)
    allow(client).to receive(:status).and_raise(KPromotora::Client::NotFound)
    get "#{endpoint}/hub-commands/#{command['id']}", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:not_found)
    allow(client).to receive(:confirm).and_raise(KPromotora::Client::RateLimited)
    post "#{endpoint}/hub-confirmations", params: { command: command }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:too_many_requests)
  end

  it 'preserves CSV review null base and explicit false policy consent without accepting row payloads' do
    command['action'] = 'imports.confirm'
    command['target'] = SecureRandom.uuid
    command['payload'] = { 'baseBatchId' => nil, 'reviewDigest' => 'a' * 64 }
    allow(client).to receive(:confirm).and_return({ 'authorizationUrl' => 'https://identity.example.test/authorize' })
    post "#{endpoint}/hub-confirmations", params: { command: command }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:confirm).with(command: command)

    command['action'] = 'imports.policy'
    command['target'] = 'synthetic-source'
    command['payload'] = { 'baseVersion' => 0, 'maxAgeHours' => 168, 'dailyLeadLimit' => 1000, 'allowUnknownConsent' => false }
    post "#{endpoint}/hub-confirmations", params: { command: command }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:confirm).with(command: command)
  end
end
