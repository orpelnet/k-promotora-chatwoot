require 'rails_helper'

RSpec.describe 'K Promotora messages', type: :request do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account, role: :administrator) }

  it 'does not let native administrator status substitute for nominal bridge grants' do
    client = instance_double(KPromotora::Client, capabilities: { 'capabilities' => [] })
    allow(KPromotora::Client).to receive(:new).and_return(client)
    get "/api/v1/accounts/#{account.id}/k_promotora/messages", headers: user.create_new_auth_token
    expect(response).to have_http_status(:forbidden)
  end
end
