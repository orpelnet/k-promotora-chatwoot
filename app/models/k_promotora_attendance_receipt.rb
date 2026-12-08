class KPromotoraAttendanceReceipt < ApplicationRecord
  belongs_to :account
  belongs_to :conversation

  validates :operation_id, presence: true, uniqueness: { scope: :account_id }
  validates :revision, numericality: { only_integer: true, greater_than: 0 }
  validates :partner, :product, format: { with: /\A[a-z0-9][a-z0-9_-]{0,39}\z/ }
end
