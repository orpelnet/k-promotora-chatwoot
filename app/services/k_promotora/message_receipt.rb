class KPromotora::MessageReceipt
  STATES = { 'sent' => 'accepted', 'delivered' => 'delivered', 'read' => 'read', 'failed' => 'failed' }.freeze
  ORDER = { 'intent' => 0, 'unknown' => 0, 'accepted' => 1, 'failed' => 2, 'delivered' => 3, 'read' => 4 }.freeze

  def self.record(inbox, status)
    return unless KPromotora::CampaignGuard.bound_account?(inbox.account)

    state = STATES[status[:status]]
    return unless state && status[:id].present?

    plans = KPromotora::MessagePlan.where(account_id: inbox.account_id).where(inbox_id: inbox.id).select(:id)
    record = KPromotora::CampaignDelivery.where(plan_id: plans, provider_id: status[:id]).first
    return unless record

    record.with_lock { record.update!(state: state) if ORDER.fetch(state) > ORDER.fetch(record.state, 0) }
  end
end
