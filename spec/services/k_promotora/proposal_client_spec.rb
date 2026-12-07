require 'rails_helper'

RSpec.describe KPromotora::ProposalClient do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account) }
  let(:client) { described_class.new(account: account, user: user) }
  let(:operation_id) { SecureRandom.uuid }
  let(:check_id) { SecureRandom.uuid }
  let(:path) { "/v1/conversations/5/proposals/#{operation_id}" }

  it 'pins conversation, operation and check in every private request' do
    expect(client).to receive(:get).with(path)
    client.detail(5, operation_id)
    expect(client).to receive(:post).with("#{path}/signature-checks", {})
    client.begin_signature(5, operation_id)
    expect(client).to receive(:get).with("#{path}/signature-checks/#{check_id}/open")
    client.signature(5, operation_id, check_id, open: true)
  end

  it 'rejects path injection before sending a request' do
    expect { client.detail('../5', operation_id) }.to raise_error(KPromotora::Client::InvalidFilter)
    expect { client.detail(5, '../capabilities') }.to raise_error(KPromotora::Client::InvalidFilter)
    expect { client.signature(5, operation_id, '../open') }.to raise_error(KPromotora::Client::InvalidFilter)
  end
end
