require 'base64'

class KPromotora::WorkspaceClient < KPromotora::Client
  RESOURCES = %w[
    eligibility presenca-connection leads recovery operations proposals adapters marketing
    core-campaigns content-studio efficiency message-authorizations
  ].freeze

  def index(resource, id = nil)
    raise InvalidFilter unless RESOURCES.include?(resource)
    raise InvalidFilter if id && (!id.is_a?(String) || !id.match?(/\A[a-zA-Z0-9_-]{1,64}\z/))

    get("/v1/workspace/#{resource}#{id ? "/#{id}" : ''}")
  end

  def search(resource, input)
    raise InvalidFilter unless %w[leads proposals marketing efficiency].include?(resource)

    post("/v1/workspace/search/#{resource}", input)
  end

  def creative_upload(campaign, input)
    creative_id!(campaign)
    post("/v1/workspace/marketing/#{campaign}/uploads", input)
  end

  def creative_library(campaign, after = nil)
    creative_id!(campaign)
    creative_id!(after) if after
    query = after ? "?#{URI.encode_www_form(after: after)}" : ''
    get("/v1/workspace/marketing/#{campaign}/assets#{query}")
  end

  def creative_media(campaign, asset)
    creative_id!(campaign)
    creative_id!(asset)
    data = perform("/v1/workspace/marketing/#{campaign}/media/#{asset}", Net::HTTP::Get, response_limit: 6.megabytes)
    validate_creative_response!(data, campaign, asset)
    bytes = Base64.strict_decode64(data['base64'])
    raise Unavailable unless bytes.bytesize <= 4_200_000 && Digest::SHA256.hexdigest(bytes) == data['checksum']

    { bytes: bytes, mime: data['mime'], checksum: data['checksum'] }
  rescue ArgumentError
    raise Unavailable
  end

  def prepare(input)
    post('/v1/workspace/drafts', input)
  end

  private

  def validate_creative_response!(data, campaign, asset)
    raise Unavailable unless data.is_a?(Hash) && data['campaignId'] == campaign && data['assetId'] == asset
    raise Unavailable unless %w[image/png image/jpeg].include?(data['mime']) && data['base64'].is_a?(String)
  end

  def creative_id!(id)
    raise InvalidFilter unless id.is_a?(String) && id.match?(/\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z/)
  end
end
