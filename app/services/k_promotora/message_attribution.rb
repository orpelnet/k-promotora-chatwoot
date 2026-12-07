class KPromotora::MessageAttribution
  def self.for(message)
    return unless eligible?(message)

    reply = message.content_attributes['in_reply_to_external_id']
    return if reply.blank?

    delivery = find_delivery(message, reply)
    return unless delivery

    reference(delivery.plan, reply)
  end

  def self.eligible?(message)
    return false unless message.incoming? && !message.private?
    return false unless KPromotora::CampaignGuard.controlled?(message.account)

    message.inbox.channel.is_a?(Channel::Whatsapp) && message.source_id.present?
  end

  def self.find_delivery(message, reply)
    plans = KPromotora::MessagePlan.where(account_id: message.account_id, inbox_id: message.inbox_id).select(:id)
    KPromotora::CampaignDelivery.where(plan_id: plans, contact_id: message.conversation.contact_id, provider_id: reply)
                                .where(state: %w[accepted delivered read]).where(created_at: ..message.created_at).first
  end

  def self.reference(plan, reply)
    { namespace: 'chatwoot', campaignId: plan.id, product: plan.payload['product'], name: plan.payload['title'], providerId: reply,
      instance: ENV.fetch('K_PROMOTORA_BRIDGE_ISSUER'), environment: ENV.fetch('K_PROMOTORA_BRIDGE_ENVIRONMENT') }
  end
end
