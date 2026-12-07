class Api::V1::Accounts::KPromotoraImportsController < Api::V1::Accounts::KPromotoraCommandsController
  def index
    render json: client.index
  end

  def show
    render json: client.detail(params[:id])
  end

  def create
    raise KPromotora::Client::InvalidFilter unless request.media_type == 'text/csv'
    raise KPromotora::Client::InvalidFilter if request.content_length > KPromotora::ImportClient::MAX_CSV_BYTES

    csv = request.body.read(KPromotora::ImportClient::MAX_CSV_BYTES + 1).force_encoding(Encoding::UTF_8)
    render json: client.preview(csv)
  end

  private

  def client
    @client ||= KPromotora::ImportClient.new(account: Current.account, user: Current.user)
  end
end
