class KPromotora::MessagePayload
  KEYS = %w[contact_ids inbox_id message product scheduled_at template_hash template_params title].freeze
  PRODUCTS = %w[clt inss siape fgts].freeze

  def initialize(account, payload)
    @account = account
    @payload = payload
  end

  def valid?
    return false unless @payload.is_a?(Hash) && @payload.keys.sort == KEYS

    valid_text? && valid_audience? && valid_inbox? && valid_schedule?
  end

  def self.approved_templates(channel)
    channel.message_templates.to_a.select do |item|
      item['status'] == 'APPROVED' && item['category'] == 'MARKETING' && text_headers?(item)
    end
  end

  def self.text_headers?(template)
    template['components'].to_a.none? { |c| c['type'] == 'HEADER' && c['format'] != 'TEXT' }
  end

  private

  def text?(key, limit)
    value = @payload[key]
    value.is_a?(String) && value.size.between?(1, limit)
  end

  def valid_text?
    params = @payload['template_params']
    text?('title', 160) && text?('message', 4096) && PRODUCTS.include?(@payload['product']) &&
      params.is_a?(Hash) && params.to_json.bytesize <= 32.kilobytes
  end

  def valid_audience?
    ids = @payload['contact_ids']
    return false unless ids.is_a?(Array) && ids.size.between?(1, 1000)
    return false unless ids.all? { |id| id.is_a?(Integer) && id.positive? }
    return false unless ids == ids.sort.uniq

    @account.contacts.where(id: ids).count == ids.size
  end

  def valid_inbox?
    inbox = @account.inboxes.find_by(id: @payload['inbox_id'])
    return false unless inbox

    inbox.channel.is_a?(Channel::Whatsapp) && inbox.channel.provider == 'whatsapp_cloud'
  end

  def valid_schedule?
    Time.iso8601(@payload.fetch('scheduled_at')).present?
  rescue ArgumentError, TypeError, KeyError
    false
  end
end
