class AddArchivedAtToInboxes < ActiveRecord::Migration[7.1]
  def change
    add_column :inboxes, :archived_at, :datetime
  end
end
