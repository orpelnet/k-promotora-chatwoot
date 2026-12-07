require 'net/http'
require 'openssl'
require 'jwt'

class KPromotora::Client
  class Unavailable < StandardError; end
  class Forbidden < StandardError; end

  MAX_RESPONSE_BYTES = 1.megabyte
  ASSERTION_TTL = 30

  def self.enabled_for?(account)
    ENV.fetch('K_PROMOTORA_BRIDGE_ENABLED', 'false') == 'true' &&
      ENV.fetch('K_PROMOTORA_BRIDGE_ACCOUNT_ID', '') == account.id.to_s
  end

  def initialize(account:, user:)
    raise Forbidden unless user.is_a?(User)

    @account = account
    @user = user
  end

  def capabilities
    get('/v1/capabilities')
  end

  def overview(days:, mode:)
    query = URI.encode_www_form(days: days, mode: mode)
    get("/v1/overview?#{query}")
  end

  def conversation(id)
    get("/v1/conversations/#{id}")
  end

  private

  def assertion(path)
    now = Time.now.to_i
    JWT.encode({
                 iss: ENV.fetch('K_PROMOTORA_BRIDGE_ISSUER'),
                 aud: ENV.fetch('K_PROMOTORA_BRIDGE_AUDIENCE'),
                 sub: @user.id.to_s, account_id: @account.id.to_s,
                 environment: ENV.fetch('K_PROMOTORA_BRIDGE_ENVIRONMENT'),
                 method: 'GET', path: path, iat: now, exp: now + ASSERTION_TTL, jti: SecureRandom.uuid
               }, OpenSSL::PKey::RSA.new(File.read(ENV.fetch('K_PROMOTORA_BRIDGE_SIGNING_KEY_FILE'))), 'RS256', typ: 'JWT')
  end

  def connection
    origin = bridge_origin
    http = Net::HTTP.new(origin.host, origin.port, nil)
    configure_tls(http)
    http.open_timeout = 3
    http.read_timeout = 10
    http.write_timeout = 3
    http.max_retries = 0
    http
  end

  def bridge_origin
    origin = URI(ENV.fetch('K_PROMOTORA_BRIDGE_ORIGIN'))
    raise Unavailable unless origin.is_a?(URI::HTTPS) && origin.path.in?(['', '/']) && !origin.userinfo && !origin.query && !origin.fragment

    origin
  end

  def configure_tls(http)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    http.ca_file = ENV.fetch('K_PROMOTORA_BRIDGE_CA_FILE')
    http.cert = OpenSSL::X509::Certificate.new(File.read(ENV.fetch('K_PROMOTORA_BRIDGE_CERT_FILE')))
    http.key = OpenSSL::PKey.read(File.read(ENV.fetch('K_PROMOTORA_BRIDGE_KEY_FILE')))
  end

  def get(path)
    raise Forbidden unless self.class.enabled_for?(@account)

    request = Net::HTTP::Get.new(path)
    request['Authorization'] = "Bearer #{assertion(path)}"
    body = +''
    connection.start do |http|
      http.request(request) do |response|
        raise Forbidden if response.code.in?(%w[401 403])
        raise Unavailable unless response.code == '200'

        response.read_body do |chunk|
          body << chunk
          raise Unavailable if body.bytesize > MAX_RESPONSE_BYTES
        end
      end
    end
    JSON.parse(body)
  rescue Forbidden
    raise
  rescue StandardError
    raise Unavailable
  end
end
