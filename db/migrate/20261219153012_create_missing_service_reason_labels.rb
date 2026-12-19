# The labels the service reasons point to, for reasons saved before labels were created on save
class CreateMissingServiceReasonLabels < ActiveRecord::Migration[7.1]
  def up
    ServiceReason.where.not(label_title: [nil, '']).find_each do |reason|
      Label.find_or_create_by!(account_id: reason.account_id, title: reason.label_title.downcase)
    end
  end

  def down; end
end
