require 'net/http'
require 'openssl'
require 'jwt'
require 'digest'

class KPromotora::Client
  class Unavailable < StandardError; end
  class Forbidden < StandardError; end
  class InvalidFilter < StandardError; end
  class Conflict < StandardError; end
  class NotFound < StandardError; end
  class RateLimited < StandardError; end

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

  def hub(kind, filters: {})
    raise InvalidFilter unless %w[partners products accounts bindings motor policy-schema rules route].include?(kind)

    query = URI.encode_www_form(filters)
    get("/v1/hub/#{kind}#{query.empty? ? '' : "?#{query}"}")
  end

  private

  def assertion(path, method: 'GET', body: nil)
    now = Time.now.to_i
    claims = {
      iss: ENV.fetch('K_PROMOTORA_BRIDGE_ISSUER'),
      aud: ENV.fetch('K_PROMOTORA_BRIDGE_AUDIENCE'),
      sub: @user.id.to_s, account_id: @account.id.to_s,
      environment: ENV.fetch('K_PROMOTORA_BRIDGE_ENVIRONMENT'),
      method: method, path: path, iat: now, exp: now + ASSERTION_TTL, jti: SecureRandom.uuid
    }
    claims[:body_sha256] = Digest::SHA256.hexdigest(body) if body
    JWT.encode(claims, OpenSSL::PKey::RSA.new(File.read(ENV.fetch('K_PROMOTORA_BRIDGE_SIGNING_KEY_FILE'))), 'RS256', typ: 'JWT')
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
    perform(path, Net::HTTP::Get)
  end

  def post(path, payload)
    perform(path, Net::HTTP::Post, JSON.generate(payload))
  end

  def build_request(path, type, body, content_type = 'application/json')
    request = type.new(path)
    request.body = body if body
    request['Content-Type'] = content_type if body
    request['Authorization'] = "Bearer #{assertion(path, method: request.method, body: body)}"
    request
  end

  def perform(path, type, payload = nil, content_type: 'application/json', response_limit: MAX_RESPONSE_BYTES)
    raise Forbidden unless self.class.enabled_for?(@account)

    request = build_request(path, type, payload, content_type)
    body = +''
    connection.start do |http|
      http.request(request) do |response|
        check_response(response)

        response.read_body do |chunk|
          body << chunk
          raise Unavailable if body.bytesize > response_limit
        end
      end
    end
    JSON.parse(body)
  rescue Forbidden, InvalidFilter, Conflict, NotFound, RateLimited
    raise
  rescue StandardError
    raise Unavailable
  end

  def check_response(response)
    raise Forbidden if response.code.in?(%w[401 403])
    raise InvalidFilter if response.code == '422'
    raise Conflict if response.code == '409'
    raise NotFound if response.code == '404'
    raise RateLimited if response.code == '429'
    raise Unavailable unless response.code == '200'
  end
end
