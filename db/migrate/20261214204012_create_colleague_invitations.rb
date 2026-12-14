class CreateColleagueInvitations < ActiveRecord::Migration[7.1]
  def change
    create_table :colleague_invitations do |t|
      t.references :account, null: false, index: false
      t.references :conversation, null: false, index: false
      t.references :inviter, null: false, index: false
      t.references :invitee, null: false, index: false
      t.integer :status, null: false, default: 0
      t.datetime :expires_at, null: false
      t.datetime :responded_at
      t.timestamps
    end

    add_index :colleague_invitations, [:invitee_id, :status]
    add_index :colleague_invitations, [:conversation_id, :status]
    add_index :colleague_invitations, [:status, :expires_at]
  end
end
