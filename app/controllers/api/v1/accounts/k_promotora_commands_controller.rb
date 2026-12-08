class Api::V1::Accounts::KPromotoraCommandsController < Api::V1::Accounts::BaseController
  rescue_from KPromotora::Client::Forbidden do
    render json: { error: 'K_PROMOTORA_FORBIDDEN' }, status: :forbidden
  end
  rescue_from KPromotora::Client::Unavailable do
    render json: { error: 'K_PROMOTORA_UNAVAILABLE' }, status: :service_unavailable
  end
  rescue_from KPromotora::Client::InvalidFilter do
    render json: { error: 'K_PROMOTORA_INVALID' }, status: :unprocessable_entity
  end
  rescue_from KPromotora::Client::Conflict do
    render json: { error: 'K_PROMOTORA_CONFLICT' }, status: :conflict
  end
  rescue_from KPromotora::Client::NotFound do
    render json: { error: 'K_PROMOTORA_NOT_FOUND' }, status: :not_found
  end
  rescue_from KPromotora::Client::RateLimited do
    render json: { error: 'K_PROMOTORA_RATE_LIMITED' }, status: :too_many_requests
  end

  def confirm
    render json: client.confirm(command: command_params)
  end

  def show
    render json: client.status(params[:id])
  end

  def complete
    render json: client.complete(authorization: params.permit(:state, :code, :issuer).to_h)
  end

  private

  def command_params
    params.require(:command).permit(:id, :action, :target, :baseRevision, :reason, payload: [
                                      :draftId, :code, :name, :kind, :partner, :product, :account, :adapter, :credentialRef,
                                      :externalProductCode, :financier, :enabled, :scope, :mode,
                                      :baseBatchId, :reviewDigest, :baseVersion, :dailyLeadLimit, :maxAgeHours, :allowUnknownConsent,
                                      { bindings: [], source: [:reference, :observedAt, :expiresAt],
                                        rules: [:id, :name, :enabled, :field, :stage, :operator, :min, :max, :value, { value: [] }] }
                                    ]).to_h
  end

  def client
    @client ||= KPromotora::CommandClient.new(account: Current.account, user: Current.user)
  end
end
