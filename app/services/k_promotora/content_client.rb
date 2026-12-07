require 'base64'
class KPromotora::ContentClient < KPromotora::WorkspaceClient
  def upload(input)
    post('/v1/workspace/content-uploads', input)
  end

  def media(id)
    creative_id!(id)
    data = perform("/v1/workspace/content-media/#{id}", Net::HTTP::Get, response_limit: 18.megabytes)
    raise Unavailable unless data['id'] == id && %w[image/png image/jpeg video/mp4].include?(data['mime'])

    bytes = Base64.strict_decode64(data.fetch('base64'))
    raise Unavailable unless bytes.bytesize <= 12.megabytes && Digest::SHA256.hexdigest(bytes) == data['checksum']

    { bytes: bytes, mime: data['mime'], checksum: data['checksum'] }
  rescue ArgumentError, KeyError
    raise Unavailable
  end

  private

  def connection
    super.tap { |http| http.read_timeout = 60 }
  end
end
