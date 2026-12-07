class KPromotora::ImportClient < KPromotora::Client
  MAX_CSV_BYTES = 10.megabytes

  def index
    get('/v1/imports')
  end

  def detail(id)
    raise InvalidFilter unless id.is_a?(String) && id.match?(/\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z/)

    get("/v1/imports/#{id}")
  end

  def preview(csv)
    raise InvalidFilter unless csv.is_a?(String) && csv.bytesize.between?(1, MAX_CSV_BYTES) && csv.valid_encoding?

    perform('/v1/imports', Net::HTTP::Post, csv, content_type: 'text/csv; charset=utf-8')
  end

  private

  def check_response(response)
    raise InvalidFilter if response.code == '413'

    super
  end
end
