class KPromotora::CampaignDelivery < ApplicationRecord
  self.table_name = 'k_promotora_campaign_deliveries'
  belongs_to :plan, class_name: 'KPromotora::MessagePlan', inverse_of: :deliveries
  belongs_to :contact
  validates :state, inclusion: { in: %w[intent accepted delivered read failed unknown suppressed] }
end
