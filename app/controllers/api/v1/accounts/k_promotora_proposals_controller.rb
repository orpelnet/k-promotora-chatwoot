class Api::V1::Accounts::KPromotoraProposalsController < Api::V1::Accounts::BaseController
  before_action :authorize_conversation
  rescue_from KPromotora::Client::Forbidden do
    render json: { error: 'K_PROMOTORA_FORBIDDEN' }, status: :forbidden
  end
  rescue_from KPromotora::Client::Unavailable do
    render json: { error: 'K_PROMOTORA_UNAVAILABLE' }, status: :service_unavailable
  end
  rescue_from KPromotora::Client::InvalidFilter do
    render json: { error: 'K_PROMOTORA_INVALID' }, status: :unprocessable_entity
  end
  rescue_from KPromotora::Client::NotFound do
    render json: { error: 'K_PROMOTORA_NOT_FOUND' }, status: :not_found
  end
  rescue_from KPromotora::Client::Conflict do
    render json: { error: 'K_PROMOTORA_SIGNATURE_UNAVAILABLE' }, status: :conflict
  end
  rescue_from KPromotora::Client::RateLimited do
    render json: { error: 'K_PROMOTORA_RATE_LIMITED' }, status: :too_many_requests
  end

  def show
    render json: client.detail(@conversation.display_id, params[:operation_id])
  end

  def create
    render json: client.begin_signature(@conversation.display_id, params[:operation_id])
  end

  def signature
    render json: client.signature(@conversation.display_id, params[:operation_id], params[:check_id])
  end

  def open_signature
    result = client.signature(@conversation.display_id, params[:operation_id], params[:check_id], open: true)
    render json: { url: official_signature_url(result.fetch('url')) }
  end

  private

  def official_signature_url(value)
    url = URI.parse(value)
    valid = [url.scheme, url.host, url.port] == ['https', 'formalizacao.presencabank.com.br', 443] &&
            [url.userinfo, url.fragment].all?(&:nil?) && url.path.match?(%r{\A/pb/[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}/?\z}i)
    raise KPromotora::Client::Unavailable unless valid

    url.to_s
  rescue URI::InvalidURIError, TypeError
    raise KPromotora::Client::Unavailable
  end

  def authorize_conversation
    response.set_header('Cache-Control', 'no-store')
    response.set_header('Referrer-Policy', 'no-referrer')
    @conversation = Current.account.conversations.find_by!(display_id: params[:conversation_id])
    authorize @conversation, :show?
  end

  def client
    @client ||= KPromotora::ProposalClient.new(account: Current.account, user: Current.user)
  end
end
