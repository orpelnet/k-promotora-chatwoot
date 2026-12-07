require 'rails_helper'

RSpec.describe KPromotora::Client do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account) }
  let(:client) { described_class.new(account: account, user: user) }
  let(:key) { OpenSSL::PKey::RSA.generate(2048) }

  it 'does not sign bot identities in the user namespace' do
    expect { described_class.new(account: account, user: build(:agent_bot)) }.to raise_error(described_class::Forbidden)
  end

  describe '.enabled_for?' do
    it 'requires both explicit enablement and the configured account' do
      with_modified_env K_PROMOTORA_BRIDGE_ENABLED: 'true', K_PROMOTORA_BRIDGE_ACCOUNT_ID: account.id.to_s do
        expect(described_class.enabled_for?(account)).to be true
        expect(described_class.enabled_for?(create(:account))).to be false
      end
      with_modified_env K_PROMOTORA_BRIDGE_ENABLED: 'false', K_PROMOTORA_BRIDGE_ACCOUNT_ID: account.id.to_s do
        expect(described_class.enabled_for?(account)).to be false
      end
    end
  end

  describe 'private requests' do
    before do
      allow(described_class).to receive(:enabled_for?).with(account).and_return(true)
      allow(File).to receive(:read).with('synthetic-signing-key').and_return(key.to_pem)
    end

    it 'signs the authenticated actor, account, environment and exact request with a short unique assertion' do
      with_modified_env K_PROMOTORA_BRIDGE_ISSUER: 'synthetic-cw', K_PROMOTORA_BRIDGE_AUDIENCE: 'synthetic-kp',
                        K_PROMOTORA_BRIDGE_ENVIRONMENT: 'staging', K_PROMOTORA_BRIDGE_SIGNING_KEY_FILE: 'synthetic-signing-key' do
        first = client.send(:assertion, '/v1/overview?days=7&mode=real')
        claims, = JWT.decode(first, key.public_key, true, algorithm: 'RS256', verify_aud: true, aud: 'synthetic-kp')
        expect(claims).to include('sub' => user.id.to_s, 'account_id' => account.id.to_s, 'environment' => 'staging',
                                  'method' => 'GET', 'path' => '/v1/overview?days=7&mode=real', 'iss' => 'synthetic-cw')
        expect(claims['exp'] - claims['iat']).to eq(30)
        second_claims, = JWT.decode(client.send(:assertion, '/v1/capabilities'), key.public_key, true, algorithm: 'RS256')
        expect(second_claims['jti']).not_to eq(claims['jti'])
      end
    end

    it 'rejects insecure, credential-bearing or path-bearing backend origins' do
      ['http://private.example.test', 'https://user:password@private.example.test', 'https://private.example.test/redirect'].each do |origin|
        with_modified_env K_PROMOTORA_BRIDGE_ORIGIN: origin do
          expect { client.send(:bridge_origin) }.to raise_error(described_class::Unavailable)
        end
      end
    end

    it 'only forwards known hub collections and encodes cursor values as query data' do
      expect(client).to receive(:get).with('/v1/hub/partners?after=bank-a%26project%3Dother&limit=20').and_return({})
      client.hub('partners', filters: { after: 'bank-a&project=other', limit: '20' })
      expect { client.hub('../commands') }.to raise_error(described_class::InvalidFilter)
    end

    it 'keeps backend filter failures distinct from transport failures' do
      expect { client.send(:check_response, instance_double(Net::HTTPResponse, code: '422')) }.to raise_error(described_class::InvalidFilter)
      expect { client.send(:check_response, instance_double(Net::HTTPResponse, code: '403')) }.to raise_error(described_class::Forbidden)
    end
  end
end
