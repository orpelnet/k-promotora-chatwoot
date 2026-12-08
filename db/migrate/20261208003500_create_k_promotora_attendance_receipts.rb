class CreateKPromotoraAttendanceReceipts < ActiveRecord::Migration[8.0]
  def change
    create_table :k_promotora_attendance_receipts do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :conversation, null: false, foreign_key: { on_delete: :cascade }
      t.uuid :operation_id, null: false
      t.bigint :revision, null: false
      t.string :partner, null: false
      t.string :product, null: false
      t.boolean :pending, null: false, default: false
      t.timestamps
    end
    add_index :k_promotora_attendance_receipts, [:account_id, :operation_id], unique: true, name: 'index_kp_attendance_operation'
    add_check_constraint :k_promotora_attendance_receipts, 'revision > 0', name: 'kp_attendance_revision_positive'
  end
end
