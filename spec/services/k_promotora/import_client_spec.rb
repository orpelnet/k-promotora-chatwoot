require 'rails_helper'

RSpec.describe KPromotora::ImportClient do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account) }
  let(:client) { described_class.new(account: account, user: user) }

  it 'forwards CSV without JSON encoding or a filesystem upload' do
    csv = "kind,cpf\r\nlead,00012345678\r\n"
    expect(client).to receive(:perform).with('/v1/imports', Net::HTTP::Post, csv, content_type: 'text/csv; charset=utf-8').and_return({})
    client.preview(csv)
  end

  it 'rejects oversized, invalid UTF-8, empty uploads and unsafe batch IDs before transport' do
    ['', 'a' * (described_class::MAX_CSV_BYTES + 1), "\xFF".dup.force_encoding(Encoding::UTF_8)].each do |csv|
      expect { client.preview(csv) }.to raise_error(KPromotora::Client::InvalidFilter)
    end
    expect { client.detail('../capabilities') }.to raise_error(KPromotora::Client::InvalidFilter)
    expect { client.detail(nil) }.to raise_error(KPromotora::Client::InvalidFilter)
  end

  it 'binds raw UTF-8 bytes into the actor assertion and preserves content type' do
    key = OpenSSL::PKey::RSA.generate(2048)
    allow(File).to receive(:read).with('synthetic-signing-key').and_return(key.to_pem)
    with_modified_env K_PROMOTORA_BRIDGE_ISSUER: 'synthetic-cw', K_PROMOTORA_BRIDGE_AUDIENCE: 'synthetic-kp',
                      K_PROMOTORA_BRIDGE_ENVIRONMENT: 'staging', K_PROMOTORA_BRIDGE_SIGNING_KEY_FILE: 'synthetic-signing-key' do
      csv = "kind,nome\r\nlead,João fictício\r\n"
      request = client.send(:build_request, '/v1/imports', Net::HTTP::Post, csv, 'text/csv; charset=utf-8')
      claims, = JWT.decode(request['Authorization'].delete_prefix('Bearer '), key.public_key, true, algorithm: 'RS256')
      expect(claims).to include('body_sha256' => Digest::SHA256.hexdigest(csv), 'path' => '/v1/imports', 'method' => 'POST')
      expect(request.body).to eq(csv)
      expect(request['Content-Type']).to eq('text/csv; charset=utf-8')
    end
  end
end
