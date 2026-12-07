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
end
