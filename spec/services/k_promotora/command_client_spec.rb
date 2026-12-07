require 'rails_helper'

RSpec.describe KPromotora::CommandClient do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account) }
  let(:client) { described_class.new(account: account, user: user) }
  let(:key) { OpenSSL::PKey::RSA.generate(2048) }

  it 'binds the exact mutation body and HTTP method in the signed actor assertion' do
    allow(File).to receive(:read).with('synthetic-signing-key').and_return(key.to_pem)
    with_modified_env K_PROMOTORA_BRIDGE_ISSUER: 'synthetic-cw', K_PROMOTORA_BRIDGE_AUDIENCE: 'synthetic-kp',
                      K_PROMOTORA_BRIDGE_ENVIRONMENT: 'staging', K_PROMOTORA_BRIDGE_SIGNING_KEY_FILE: 'synthetic-signing-key' do
      request = client.send(:build_request, '/v1/hub/commands', Net::HTTP::Post, '{"amount":"0007"}')
      claims, = JWT.decode(request['Authorization'].delete_prefix('Bearer '), key.public_key, true, algorithm: 'RS256')
      expect(claims).to include('sub' => user.id.to_s, 'method' => 'POST', 'path' => '/v1/hub/commands',
                                'body_sha256' => Digest::SHA256.hexdigest(request.body))
      expect(request['Content-Type']).to eq('application/json')
    end
  end

  it 'keeps the command immutable and never lets status IDs change the private request path' do
    command = { 'id' => SecureRandom.uuid, 'reason' => 'Verified catalog' }
    expect(client).to receive(:post).with('/v1/hub/confirmations', { command: command })
    client.confirm(command: command)
    expect { client.status('../capabilities') }.to raise_error(KPromotora::Client::InvalidFilter)
  end
end
