require 'rails_helper'

RSpec.describe Api::V1::Accounts::KPromotoraAttendanceController, type: :request do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account, role: :administrator) }
  let(:conversation) { create(:conversation, account: account) }
  let(:path) { "/api/v1/accounts/#{account.id}/k_promotora/conversations/#{conversation.display_id}/attendance" }
  let(:attributes) { { operation_id: SecureRandom.uuid, revision: 1, partner: 'presenca', product: 'clt', pending: true } }

  before { allow(ENV).to receive(:fetch).and_call_original }

  it 'requires authentication and an explicitly enabled integration' do
    post path, params: { attendance: attributes }, as: :json
    expect(response).to have_http_status(:unauthorized)
    post path, params: { attendance: attributes }, headers: user.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
    expect(KPromotoraAttendanceReceipt.count).to eq(0)
  end

  it 'uses account and conversation authorization, validates tags and records idempotent receipts' do
    allow(ENV).to receive(:fetch).with('K_PROMOTORA_ROUTING_ENABLED', 'false').and_return('true')
    headers = user.create_new_auth_token
    post path, params: { attendance: attributes.merge(partner: 'unsafe tag') }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    post path, params: { attendance: attributes }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('revision' => 1, 'conversation_id' => conversation.display_id)
    post path, params: { attendance: attributes }, headers: headers, as: :json
    expect(KPromotoraAttendanceReceipt.count).to eq(1)
    stranger = create(:user, account: create(:account), role: :administrator)
    post path, params: { attendance: attributes }, headers: stranger.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end
end
