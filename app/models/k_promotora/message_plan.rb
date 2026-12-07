require 'digest'

class KPromotora::MessagePlan < ApplicationRecord
  self.table_name = 'k_promotora_message_plans'
  belongs_to :account
  belongs_to :inbox
  belongs_to :user
  belongs_to :approver, class_name: 'User', optional: true
  belongs_to :campaign, optional: true
  has_many :deliveries, class_name: 'KPromotora::CampaignDelivery', foreign_key: :plan_id, inverse_of: :plan, dependent: :restrict_with_error
  validates :state, inclusion: { in: %w[draft approved scheduled paused completed] }
  validates :digest, presence: true
  validate :valid_payload, if: :review_payload?

  def self.fingerprint(value)
    Digest::SHA256.hexdigest(JSON.generate(canonical(value)))
  end

  def self.canonical(value)
    case value
    when Hash then value.sort.to_h.transform_values { |item| canonical(item) }
    when Array then value.map { |item| canonical(item) }
    else value
    end
  end

  def authorization!(id, action, actor = user)
    data = KPromotora::WorkspaceClient.new(account: account, user: actor).index('message-authorizations', id)
    matches = data.values_at('target', 'revision', 'digest', 'action') == [self.id, revision, digest, action]
    raise KPromotora::Client::Conflict unless matches && Time.iso8601(data.fetch('expires_at')) > Time.current

    data
  end

  def live_authority!
    raise KPromotora::Client::Forbidden unless state == 'scheduled' && authorization_expires_at&.future?

    authorization!(approval_id, 'approve', approver)
    authorization!(schedule_id, 'schedule')
  end

  def public_data(counts: deliveries.group(:state).count)
    as_json(only: %i[id revision payload digest state campaign_id approval_id schedule_id authorization_expires_at updated_at]).merge(
      'namespace' => 'chatwoot', 'counts' => counts
    )
  end

  private

  def review_payload?
    new_record? || will_save_change_to_payload? || will_save_change_to_digest? || will_save_change_to_inbox_id?
  end

  def valid_payload
    valid = KPromotora::MessagePayload.new(account, payload).valid?
    errors.add(:payload, 'invalid') unless valid
    errors.add(:digest, 'invalid') unless digest == self.class.fingerprint(payload)
    errors.add(:inbox, 'invalid') unless inbox_id == payload['inbox_id']
  end
end
