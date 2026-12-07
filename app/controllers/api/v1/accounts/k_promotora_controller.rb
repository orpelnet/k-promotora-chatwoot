class Api::V1::Accounts::KPromotoraController < Api::V1::Accounts::BaseController
  rescue_from KPromotora::Client::Forbidden do
    render json: { error: 'K_PROMOTORA_FORBIDDEN' }, status: :forbidden
  end
  rescue_from KPromotora::Client::Unavailable do
    render json: { error: 'K_PROMOTORA_UNAVAILABLE' }, status: :service_unavailable
  end
  rescue_from KPromotora::Client::InvalidFilter do
    render json: { error: 'K_PROMOTORA_FILTER_INVALID' }, status: :unprocessable_entity
  end

  def capabilities
    unless KPromotora::Client.enabled_for?(Current.account)
      render json: { capabilities: [], readOnly: true, enabled: false }
      return
    end

    render json: client.capabilities.merge('enabled' => true)
  end

  def overview
    days = params.fetch(:days, '7')
    mode = params.fetch(:mode, 'real')
    unless %w[7 30 90].include?(days) && %w[real synthetic].include?(mode)
      render json: { error: 'K_PROMOTORA_FILTER_INVALID' }, status: :unprocessable_entity
      return
    end

    render json: client.overview(days: days, mode: mode)
  end

  def conversation
    conversation = Current.account.conversations.find_by!(display_id: params[:conversation_id])
    authorize conversation, :show?
    render json: client.conversation(conversation.display_id)
  end

  def hub
    valid_types = %w[limit after product scope target].all? { |key| !params.key?(key) || params[key].is_a?(String) }
    raise KPromotora::Client::InvalidFilter unless valid_types

    filters = params.permit(:limit, :after, :product, :scope, :target).to_h
    render json: client.hub(params[:kind], filters: filters)
  end

  private

  def client
    @client ||= KPromotora::Client.new(account: Current.account, user: Current.user)
  end
end
