class KPromotora::MarketingConsent < ApplicationRecord
  self.table_name = 'k_promotora_marketing_consents'
  belongs_to :account
  belongs_to :contact
  belongs_to :inbox
  validates :evidence, length: { in: 10..500 }
  validates :product, inclusion: { in: %w[clt inss siape fgts] }
  validate :scope_and_window

  def self.current_for(plan, contact)
    where(account: plan.account, contact: contact, inbox_id: plan.payload['inbox_id'], product: plan.payload['product'], revoked_at: nil)
      .where.not(authorization_id: nil).where(observed_at: ..Time.current).where(expires_at: Time.current..).order(observed_at: :desc).first
  end

  def review_data
    { 'id' => id, 'contact_id' => contact_id, 'inbox_id' => inbox_id, 'product' => product, 'evidence' => evidence,
      'observed_at' => observed_at.iso8601(3), 'expires_at' => expires_at.iso8601(3) }
  end

  private

  def scope_and_window
    errors.add(:base, 'Invalid consent scope') unless account_id == contact&.account_id && account_id == inbox&.account_id
    errors.add(:base, 'Invalid consent validity') unless valid_window?
  end

  def valid_window?
    return false unless observed_at && expires_at

    observed_at <= Time.current && expires_at > observed_at && expires_at <= observed_at + 365.days
  end
end
