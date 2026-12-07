require 'rails_helper'

RSpec.describe KPromotora::WorkspaceClient do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account) }
  let(:client) { described_class.new(account: account, user: user) }

  it 'uses only known account-scoped resources and supports underscored adapter account codes' do
    expect(client).to receive(:get).with('/v1/workspace/adapters/presenca_clt')
    client.index('adapters', 'presenca_clt')
    expect { client.index('arbitrary') }.to raise_error(KPromotora::Client::InvalidFilter)
    expect { client.index('leads', '../operations') }.to raise_error(KPromotora::Client::InvalidFilter)
  end

  it 'keeps sensitive search data in signed POST bodies rather than URLs' do
    expect(client).to receive(:post).with('/v1/workspace/search/leads', { 'query' => 'Synthetic name', 'after' => '0002' })
    client.search('leads', { 'query' => 'Synthetic name', 'after' => '0002' })
    expect { client.search('operations', {}) }.to raise_error(KPromotora::Client::InvalidFilter)
  end

  it 'forwards a transient draft to the financial backend without persisting a Rails model' do
    input = { 'action' => 'leads.save', 'target' => '12', 'input' => { 'fields' => { 'telefone' => '11999999999' } } }
    expect(client).to receive(:post).with('/v1/workspace/drafts', input)
    client.prepare(input)
  end

  it 'validates media identity, checksum and type before returning the exact bytes' do
    campaign = SecureRandom.uuid
    asset = SecureRandom.uuid
    bytes = 'synthetic raster'
    data = { 'campaignId' => campaign, 'assetId' => asset, 'mime' => 'image/png',
             'base64' => Base64.strict_encode64(bytes), 'checksum' => Digest::SHA256.hexdigest(bytes) }
    allow(client).to receive(:perform).and_return(data)
    expect(client.creative_media(campaign, asset)).to eq({ bytes: bytes, mime: 'image/png', checksum: data['checksum'] })
    expect(client).to have_received(:perform).with("/v1/workspace/marketing/#{campaign}/media/#{asset}", Net::HTTP::Get,
                                                   response_limit: 6.megabytes)
    data['checksum'] = 'wrong'
    expect { client.creative_media(campaign, asset) }.to raise_error(KPromotora::Client::Unavailable)
    data['mime'] = 'image/svg+xml'
    expect { client.creative_media(campaign, asset) }.to raise_error(KPromotora::Client::Unavailable)
    expect { client.creative_media('../other', asset) }.to raise_error(KPromotora::Client::InvalidFilter)
  end
end
