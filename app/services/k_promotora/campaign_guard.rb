class KPromotora::CampaignGuard
  def self.bound_account?(account)
    ENV.fetch('K_PROMOTORA_BRIDGE_ACCOUNT_ID', '') == account.id.to_s
  end

  def self.controlled?(account)
    KPromotora::Client.enabled_for?(account) && ENV.fetch('K_PROMOTORA_MESSAGES_CONTROL_ENABLED', 'false') == 'true'
  end

  def self.plan(campaign)
    campaign.id && KPromotora::MessagePlan.find_by(campaign_id: campaign.id)
  end

  def self.check!(campaign)
    return unless campaign.one_off?

    existing = plan(campaign)
    return unless existing || controlled?(campaign.account)

    check_enabled!(campaign, existing)
    existing.live_authority!
    verify_snapshot!(campaign, existing.payload)
  end

  def self.check_enabled!(campaign, existing)
    raise KPromotora::Client::Forbidden unless existing && controlled?(campaign.account)
    raise KPromotora::Client::Forbidden unless ENV.fetch('K_PROMOTORA_MESSAGES_SEND_ENABLED', 'false') == 'true'
  end

  def self.verify_snapshot!(campaign, payload)
    fields = %w[title message inbox_id template_params]
    raise KPromotora::Client::Conflict unless campaign.attributes.slice(*fields) == payload.slice(*fields)
    raise KPromotora::Client::Conflict unless campaign.scheduled_at == Time.iso8601(payload.fetch('scheduled_at'))
    raise KPromotora::Client::Forbidden if campaign.scheduled_at.future?
  end

  def self.protect_mutation(campaign)
    return unless campaign.one_off?
    return unless controlled?(campaign.account) || plan(campaign)
    return if campaign.k_promotora_internal

    allowed = %w[campaign_status started_at completed_at updated_at whatsapp_cursor]
    return if campaign.persisted? && campaign.changes.except(*allowed).empty?

    campaign.errors.add(:base, 'Use K Promotora message approval')
  end
end
