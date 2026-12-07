class CreateKPromotoraMessageOperations < ActiveRecord::Migration[7.1]
  def change
    create_plans
    create_consents
    create_deliveries
  end

  private

  def create_plans
    create_table :k_promotora_message_plans, id: :uuid do |t|
      t.references :account, null: false, index: true
      t.references :inbox, null: false
      t.references :user, null: false
      t.references :approver, null: true
      t.references :campaign, index: { unique: true }
      t.integer :revision, null: false, default: 1
      t.jsonb :payload, null: false, default: {}
      t.string :digest, null: false
      t.string :state, null: false, default: 'draft'
      t.uuid :approval_id
      t.uuid :schedule_id
      t.datetime :authorization_expires_at
      t.timestamps
    end
  end

  def create_consents
    create_table :k_promotora_marketing_consents, id: :uuid do |t|
      t.references :account, null: false
      t.references :contact, null: false
      t.references :inbox, null: false
      t.string :product, null: false
      t.string :evidence, null: false
      t.datetime :observed_at, null: false
      t.datetime :expires_at, null: false
      t.datetime :revoked_at
      t.uuid :authorization_id
      t.timestamps
    end
    add_index :k_promotora_marketing_consents, [:account_id, :inbox_id, :contact_id, :product], name: 'kp_marketing_consent_scope'
    add_index :k_promotora_marketing_consents, :authorization_id, unique: true
  end

  def create_deliveries
    create_table :k_promotora_campaign_deliveries do |t|
      t.uuid :plan_id, null: false
      t.references :contact, null: false
      t.string :state, null: false
      t.string :reason
      t.string :provider_id
      t.string :digest, null: false
      t.uuid :consent_id
      t.timestamps
    end
    # The unique send claim serializes concurrent batches; no lease can authorize a second send.
    add_index :k_promotora_campaign_deliveries, :provider_id
    add_index :k_promotora_campaign_deliveries, [:plan_id, :contact_id], unique: true, name: 'kp_campaign_recipient_once'
  end
end
