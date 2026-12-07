class KPromotora::MarketingOptOut
  WORDS = ['parar', 'sair', 'stop', 'cancelar marketing', 'não quero receber publicidade'].freeze

  def self.record(message)
    return unless message.incoming? && !message.private?
    return unless KPromotora::CampaignGuard.bound_account?(message.account) && message.inbox.channel.is_a?(Channel::Whatsapp)
    return unless WORDS.include?(message.content.to_s.strip.downcase)

    contact = message.conversation.contact
    contact.with_lock do
      contact.update!(custom_attributes: contact.custom_attributes.merge('marketing_opt_out' => true))
      KPromotora::MarketingConsent.where(account: message.account, contact: contact, inbox: message.inbox, revoked_at: nil)
                                  .find_each(batch_size: 100) { |consent| consent.update!(revoked_at: Time.current) }
    end
  end
end
