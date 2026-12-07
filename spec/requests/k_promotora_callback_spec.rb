require 'rails_helper'

RSpec.describe 'K Promotora confirmation callback page', type: :request do
  before do
    # Keep routing and response filters; SPA rendering is covered by Vite/browser checks.
    allow(DashboardController).to receive(:new).and_wrap_original do |constructor|
      controller = constructor.call
      allow(controller).to receive(:index) { controller.head :ok }
      controller
    end
  end

  it 'prevents authorization codes from being sent as referrers or cached with the SPA response' do
    get '/app/accounts/1/k-promotora/confirmation', params: { code: 'synthetic-one-use-code', state: 'synthetic-state' }
    expect(response).to have_http_status(:ok)
    expect(response.headers['Referrer-Policy']).to eq('no-referrer')
    expect(response.headers['Cache-Control']).to include('no-store')
  end

  it 'does not change the referrer policy for ordinary dashboard navigation' do
    get '/app/accounts/1/dashboard'
    expect(response).to have_http_status(:ok)
    expect(response.headers['Referrer-Policy']).not_to eq('no-referrer')
  end
end
