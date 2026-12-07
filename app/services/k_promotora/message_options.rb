class KPromotora::MessageOptions
  def initialize(account)
    @account = account
  end

  def call(after:, query:)
    {
      inboxes: inboxes,
      contacts: contacts(after, query).map { |c| { id: c.id, name: c.name } },
      send_enabled: ENV.fetch('K_PROMOTORA_MESSAGES_SEND_ENABLED', 'false') == 'true'
    }
  end

  private

  def inboxes
    @account.inboxes.includes(:channel).limit(200).filter_map do |inbox|
      next unless inbox.channel.is_a?(Channel::Whatsapp) && inbox.channel.provider == 'whatsapp_cloud'

      { id: inbox.id, name: inbox.name, templates: KPromotora::MessagePayload.approved_templates(inbox.channel) }
    end
  end

  def contacts(after, query)
    raise KPromotora::Client::InvalidFilter unless after.to_s.match?(/\A\d{1,15}\z/)

    table = Contact.arel_table
    rows = @account.contacts.where(table[:id].gt(after.to_i))
    rows = rows.where(table[:name].matches("%#{ActiveRecord::Base.sanitize_sql_like(query.to_s.first(80))}%")) if query.present?
    rows.order(:id).limit(51)
  end
end
