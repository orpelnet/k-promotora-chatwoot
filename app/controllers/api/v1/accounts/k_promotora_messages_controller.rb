class Api::V1::Accounts::KPromotoraMessagesController < Api::V1::Accounts::KPromotoraCommandsController
  before_action :no_store
  rescue_from ActiveRecord::RecordInvalid, ArgumentError, KeyError do
    render json: { error: 'K_PROMOTORA_INVALID' }, status: :unprocessable_entity
  end

  def index
    service.access!('marketing:read')
    plans = KPromotora::MessagePlan.where(account: Current.account).order(created_at: :desc).limit(50).to_a
    counts = KPromotora::CampaignDelivery.where(plan_id: plans.map(&:id)).group(:plan_id, :state).count
    consents = KPromotora::MarketingConsent.where(account: Current.account).order(created_at: :desc).limit(50)
    render json: { namespace: 'chatwoot', campaigns: plans.map do |plan|
      plan.public_data(counts: counts_for(plan, counts))
    end, consents: consents.as_json }
  end

  def options
    service.access!('marketing:read')
    render json: KPromotora::MessageOptions.new(Current.account).call(after: params.fetch(:after, '0'), query: params[:query])
  end

  def save
    data = message_plan_params
    raise KPromotora::Client::InvalidFilter unless data['revision'].is_a?(Integer) && data['revision'] >= 0

    render json: service.save(data.fetch('id'), data['revision'], data.fetch('payload')).public_data
  end

  def apply
    render json: service.apply(params[:id], params.require(:command_id), params.require(:decision)).public_data
  end

  def pause
    render json: service.pause(params[:id]).public_data
  end

  def consent
    service.access!('marketing:approve')
    data = params.require(:consent).permit(:id, :contact_id, :inbox_id, :product, :evidence, :observed_at, :expires_at).to_h
    record = KPromotora::MarketingConsent.create!(data.merge(account: Current.account))
    render json: { id: record.id, version: 1, digest: KPromotora::MessagePlan.fingerprint(record.review_data) }
  end

  def authorize_consent
    service.access!('marketing:approve')
    record = KPromotora::MarketingConsent.where(account: Current.account).find(params[:id])
    digest = KPromotora::MessagePlan.fingerprint(record.review_data)
    proof = consent_proof(record, digest)

    record.with_lock do
      raise KPromotora::Client::Conflict if record.revoked_at || KPromotora::MessagePlan.fingerprint(record.review_data) != digest

      record.update!(authorization_id: proof.fetch('id'))
    end
    render json: record.as_json
  end

  def revoke
    service.access!('marketing:pause')
    record = KPromotora::MarketingConsent.where(account: Current.account).find(params[:id])
    record.update!(revoked_at: Time.current)
    head :ok
  end

  private

  def message_plan_params
    fields = [:title, :message, :product, :inbox_id, :scheduled_at, { contact_ids: [], template_params: {} }]
    params.require(:message_plan).permit(:id, :revision, payload: fields).to_h
  end

  def counts_for(plan, counts)
    counts.each_with_object({}) { |((id, state), count), result| result[state] = count if id == plan.id }
  end

  def consent_proof(record, digest)
    proof = KPromotora::WorkspaceClient.new(account: Current.account, user: Current.user).index('message-authorizations', params.require(:command_id))
    expected = [record.id, 1, digest, 'consent']
    raise KPromotora::Client::Conflict unless proof.values_at('target', 'revision', 'digest', 'action') == expected

    proof
  end

  def service
    @service ||= KPromotora::MessagePlanning.new(account: Current.account, user: Current.user)
  end

  def no_store
    response.headers['Cache-Control'] = 'no-store'
  end
end
