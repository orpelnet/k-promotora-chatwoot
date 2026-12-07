class KPromotora::MessageTemplate
  TEXT_COMPONENTS = %w[HEADER BODY].freeze
  def initialize(account, payload)
    @account = account
    @payload = payload
  end

  def prepare
    inbox = @account.inboxes.find(@payload.fetch('inbox_id'))
    raise KPromotora::Client::InvalidFilter unless inbox.channel.is_a?(Channel::Whatsapp)

    params = @payload.fetch('template_params')
    template = find_template(inbox.channel, params)
    values = validated_values(params)
    validate_placeholders!(template, values)
    body = template.fetch('components').find { |c| c['type'] == 'BODY' }.fetch('text')
    message = body.gsub(/\{\{(\w+)\}\}/) { values.fetch('body', {}).fetch(Regexp.last_match(1)) }
    @payload.merge('message' => message, 'template_hash' => KPromotora::MessagePlan.fingerprint(template))
  end

  private

  def find_template(channel, params)
    template = KPromotora::MessagePayload.approved_templates(channel).find do |item|
      item.values_at('name', 'language') == params.values_at('name', 'language')
    end
    raise KPromotora::Client::InvalidFilter unless template

    template
  end

  def validated_values(params)
    raise KPromotora::Client::InvalidFilter unless (params.keys - %w[name language processed_params]).empty?

    values = params.fetch('processed_params')
    raise KPromotora::Client::InvalidFilter unless values.is_a?(Hash) && values.keys.all? { |key| %w[body header].include?(key) }
    raise KPromotora::Client::InvalidFilter unless values.values.all? { |group| valid_group?(group) }

    values
  end

  def valid_group?(group)
    group.is_a?(Hash) && group.values.all? { |value| value.is_a?(String) && value.size.between?(1, 1000) && value.exclude?('{{') }
  end

  def validate_placeholders!(template, values)
    template.fetch('components').each do |component|
      next unless TEXT_COMPONENTS.include?(component['type'])

      placeholders = component['text'].to_s.scan(/\{\{(\w+)\}\}/).flatten
      group = values.fetch(component['type'].downcase, {})
      raise KPromotora::Client::InvalidFilter unless placeholders.all? { |key| group[key].present? }
    end
  end
end
