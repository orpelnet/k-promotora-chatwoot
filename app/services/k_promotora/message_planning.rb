class KPromotora::MessagePlanning
  def initialize(account:, user:)
    @account = account
    @user = user
  end

  def access!(capability)
    caps = KPromotora::Client.new(account: @account, user: @user).capabilities.fetch('capabilities')
    raise KPromotora::Client::Forbidden unless caps.include?('marketing:read') && caps.include?(capability)
    raise KPromotora::Client::Forbidden unless KPromotora::CampaignGuard.controlled?(@account)
  end

  def save(id, revision, payload)
    access!('marketing:edit')
    payload = KPromotora::MessageTemplate.new(@account, payload).prepare
    digest = KPromotora::MessagePlan.fingerprint(payload)
    if revision.zero?
      KPromotora::MessagePlan.create!(id: id, account: @account, user: @user, inbox_id: payload['inbox_id'], payload: payload, digest: digest)
    else
      plan = find(id)
      plan.with_lock do
        raise KPromotora::Client::Conflict unless plan.revision == revision && plan.campaign_id.nil?

        plan.update!(payload: payload, inbox_id: payload['inbox_id'], digest: digest, revision: revision + 1, state: 'draft', approval_id: nil,
                     schedule_id: nil, user: @user)
      end
      plan
    end
  end

  def find(id)
    @account_scope ||= KPromotora::MessagePlan.where(account: @account)
    @account_scope.find(id)
  end

  def apply(id, command_id, action)
    access!(action == 'approve' ? 'marketing:approve' : 'marketing:publish')
    plan = find(id)
    # Read authority outside the SQL transaction. Exact snapshot is checked again under the row lock.
    version = plan.revision
    digest = plan.digest
    proof = plan.authorization!(command_id, action, @user)
    plan.authorization!(plan.approval_id, 'approve', plan.approver) if action == 'schedule'
    plan.with_lock do
      raise KPromotora::Client::Conflict unless plan.revision == version && plan.digest == digest

      apply_decision!(plan, action, proof, command_id)
    end
    plan
  end

  def pause(id)
    access!('marketing:pause')
    plan = find(id)
    plan.with_lock { plan.update!(state: 'paused') unless plan.state == 'completed' }
    plan
  end

  private

  def apply_decision!(plan, action, proof, command_id)
    if action == 'schedule'
      materialize!(plan, proof, command_id)
    elsif action == 'approve' && plan.campaign_id.nil?
      plan.update!(state: 'approved', approval_id: command_id, approver: @user, user: @user)
    else
      raise KPromotora::Client::InvalidFilter
    end
  end

  def materialize!(plan, proof, command_id)
    return if plan.schedule_id == command_id

    validate_schedule!(plan, proof)
    campaign = plan.campaign || create_campaign(plan)
    campaign.update!(campaign_status: 'active', k_promotora_internal: true)
    plan.update!(campaign: campaign, state: 'scheduled', schedule_id: command_id, user: @user,
                 authorization_expires_at: proof.fetch('expires_at'))
  end

  def create_campaign(plan)
    attributes = plan.payload.except('contact_ids', 'product', 'template_hash')
    @account.campaigns.create!(attributes.merge(k_promotora_internal: true, audience: [], trigger_rules: {}))
  end

  def validate_schedule!(plan, proof)
    raise KPromotora::Client::Conflict unless %w[approved paused].include?(plan.state) && plan.approval_id
    raise KPromotora::Client::Forbidden unless ENV.fetch('K_PROMOTORA_MESSAGES_SEND_ENABLED', 'false') == 'true'

    schedule = Time.iso8601(plan.payload.fetch('scheduled_at'))
    raise KPromotora::Client::Conflict unless plan.campaign_id || schedule.between?(Time.current, 30.days.from_now)
    raise KPromotora::Client::Conflict unless schedule < Time.iso8601(proof.fetch('expires_at'))
  end
end
