class CreateApprovals < ActiveRecord::Migration[8.0]
  def change
    create_table :approvals do |t|
      t.references :time_off_request, null: false, foreign_key: true
      t.references :approver, null: false, foreign_key: { to_table: :users }
      t.integer :previous_status, null: false
      t.integer :new_status, null: false
      t.text :comment

      t.datetime :created_at, null: false
    end
  end
end
