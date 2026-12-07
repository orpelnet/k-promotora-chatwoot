class KPromotora::WorkspaceClient < KPromotora::Client
  RESOURCES = %w[leads recovery operations proposals adapters marketing].freeze

  def index(resource, id = nil)
    raise InvalidFilter unless RESOURCES.include?(resource)
    raise InvalidFilter if id && (!id.is_a?(String) || !id.match?(/\A[a-zA-Z0-9_-]{1,64}\z/))

    get("/v1/workspace/#{resource}#{id ? "/#{id}" : ''}")
  end

  def search(resource, input)
    raise InvalidFilter unless %w[leads proposals marketing].include?(resource)

    post("/v1/workspace/search/#{resource}", input)
  end

  def prepare(input)
    post('/v1/workspace/drafts', input)
  end
end
