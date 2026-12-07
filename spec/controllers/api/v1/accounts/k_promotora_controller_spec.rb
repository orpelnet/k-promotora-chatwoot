require 'rails_helper'

RSpec.describe 'K Promotora API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:administrator) { create(:user, account: account, role: :administrator) }
  let(:client) { instance_double(KPromotora::Client) }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/k_promotora" }

  before do
    allow(KPromotora::Client).to receive(:enabled_for?).with(account).and_return(true)
    allow(KPromotora::Client).to receive(:new).and_return(client)
    allow(client).to receive(:overview).and_return({})
  end

  it 'requires an authenticated member of the account' do
    get "#{endpoint}/overview"
    expect(response).to have_http_status(:unauthorized)
    expect(client).not_to have_received(:overview)
  end

  it 'does not give administrators implicit financial access' do
    allow(client).to receive(:overview).and_raise(KPromotora::Client::Forbidden)
    get "#{endpoint}/overview", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:forbidden)
  end

  it 'uses the authenticated actor for explicitly granted agents' do
    allow(client).to receive(:overview).with(days: '7', mode: 'real').and_return({ 'configured' => true })
    get "#{endpoint}/overview", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(KPromotora::Client).to have_received(:new).with(account: account, user: agent)
  end

  it 'rejects a user from another account before calling the private service' do
    outsider = create(:user, account: create(:account), role: :administrator)
    get "#{endpoint}/overview", headers: outsider.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(KPromotora::Client).not_to have_received(:new)
  end

  it 'hides the disabled module without contacting the backend' do
    allow(KPromotora::Client).to receive(:enabled_for?).with(account).and_return(false)
    get "#{endpoint}/capabilities", headers: agent.create_new_auth_token
    expect(response.parsed_body).to include('enabled' => false, 'capabilities' => [])
    expect(KPromotora::Client).not_to have_received(:new)
  end

  it 'reports backend failure and rejects invalid filters' do
    allow(client).to receive(:overview).and_raise(KPromotora::Client::Unavailable)
    get "#{endpoint}/overview", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:service_unavailable)
    get "#{endpoint}/overview", params: { days: '5000' }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'checks native conversation visibility before reading the financial context' do
    conversation = create(:conversation, account: account)
    allow(client).to receive(:conversation).with(conversation.display_id).and_return({ 'journeys' => [] })
    get "#{endpoint}/conversations/#{conversation.display_id}", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(client).not_to have_received(:conversation)

    get "#{endpoint}/conversations/#{conversation.display_id}", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(client).to have_received(:conversation).with(conversation.display_id)
  end

  it 'preserves hub authorization and filter failures from the private service' do
    allow(client).to receive(:hub).and_raise(KPromotora::Client::Forbidden)
    get "#{endpoint}/hub/partners", headers: administrator.create_new_auth_token
    expect(response).to have_http_status(:forbidden)

    allow(client).to receive(:hub).with('motor', filters: { 'limit' => '20' }).and_return({ 'records' => [] })
    get "#{endpoint}/hub/motor", params: { limit: '20' }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to eq('records' => [])

    allow(client).to receive(:hub).and_raise(KPromotora::Client::InvalidFilter)
    get "#{endpoint}/hub/motor", params: { limit: '101' }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'does not contact the hub for another account or an unauthenticated user' do
    allow(client).to receive(:hub)
    get "#{endpoint}/hub/partners"
    expect(response).to have_http_status(:unauthorized)
    outsider = create(:user, account: create(:account), role: :administrator)
    get "#{endpoint}/hub/partners", headers: outsider.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(client).not_to have_received(:hub)
  end

  it 'rejects malformed hub filter types before forwarding the request' do
    allow(client).to receive(:hub)
    get "#{endpoint}/hub/motor", params: { limit: ['20'] }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unprocessable_entity)
    expect(client).not_to have_received(:hub)
  end
end
