class KPromotora::MessageBatch
  BATCH_SIZE = 100

  def initialize(campaign)
    @campaign = campaign
    @plan = KPromotora::CampaignGuard.plan(campaign)
  end

  def perform(cursor)
    KPromotora::CampaignGuard.check!(@campaign.reload)
    ids = @plan.payload.fetch('contact_ids').select { |id| id > cursor }.first(BATCH_SIZE)
    @plan.account.contacts.where(id: ids).order(:id).each { |contact| deliver(contact) }
    if ids.size == BATCH_SIZE
      ids.last
    else
      @plan.update!(state: 'completed')
      nil
    end
  end

  private

  def deliver(contact)
    KPromotora::CampaignGuard.check!(@campaign.reload)
    existing = @plan.deliveries.find_by(contact: contact)
    return if existing

    consent = KPromotora::MarketingConsent.current_for(@plan, contact)
    reason = suppression(contact, consent)
    delivery = @plan.deliveries.create!(contact: contact, digest: @plan.digest, consent_id: consent&.id,
                                        state: reason ? 'suppressed' : 'intent', reason: reason)
    return if reason

    # The unique intent is committed before the effect; interruption never makes it sendable again.
    send_template(contact, delivery)
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  def suppression(contact, consent)
    return 'CONSENT_REQUIRED' unless consent
    return 'CONTACT_BLOCKED' if contact.blocked? || contact.custom_attributes['marketing_opt_out'] == true
    return 'PHONE_REQUIRED' if contact.phone_number.blank?
    return 'TEMPLATE_NOT_APPROVED' unless approved_template

    nil
  end

  def approved_template
    KPromotora::MessagePayload.approved_templates(@campaign.inbox.channel.reload).find do |item|
      KPromotora::MessagePlan.fingerprint(item) == @plan.payload['template_hash']
    end
  end

  def send_template(contact, delivery)
    params = Whatsapp::LiquidTemplateProcessorService.new(campaign: @campaign, contact: contact).process_template_params(@campaign.template_params)
    raise KPromotora::Client::InvalidFilter unless params

    channel = @campaign.inbox.channel
    name, namespace, language, parameters = Whatsapp::TemplateProcessorService.new(channel: channel, template_params: params).call
    raise KPromotora::Client::InvalidFilter unless name && parameters

    # Fresh checks after rendering and directly before the paid request.
    KPromotora::CampaignGuard.check!(@campaign.reload)
    raise KPromotora::Client::Forbidden if suppression(contact.reload, KPromotora::MarketingConsent.current_for(@plan.reload, contact))

    remote = channel.send_template(contact.phone_number, { name: name, namespace: namespace, lang_code: language, parameters: parameters }, nil)
    delivery.update!(state: remote.present? ? 'accepted' : 'unknown', provider_id: remote.presence)
  rescue StandardError
    delivery.update!(state: 'unknown', reason: 'RESULT_REQUIRES_REVIEW')
  end
end
