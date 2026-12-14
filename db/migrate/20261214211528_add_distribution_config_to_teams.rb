# The distribution rules move from the inbox to the team. Each team starts with the rules of
# the inbox where most of its conversations are.
class AddDistributionConfigToTeams < ActiveRecord::Migration[7.1]
  RULE_KEYS = %w[distribution_mode max_assignment_limit response_timeout_minutes
                 consecutive_assignment_limit accept_timeout_on_transfer].freeze

  class MigrationTeam < ApplicationRecord
    self.table_name = 'teams'
  end

  class MigrationInbox < ApplicationRecord
    self.table_name = 'inboxes'
  end

  class MigrationConversation < ApplicationRecord
    self.table_name = 'conversations'
  end

  def up
    add_column :teams, :distribution_config, :jsonb, default: {}, null: false
    MigrationTeam.reset_column_information

    MigrationTeam.find_each do |team|
      config = rules_of_busiest_inbox(team.id)
      team.update!(distribution_config: config) if config.present?
    end
  end

  def down
    remove_column :teams, :distribution_config
  end

  private

  def rules_of_busiest_inbox(team_id)
    inbox_id = MigrationConversation.where(team_id: team_id).group(:inbox_id).count.max_by { |_inbox_id, count| count }&.first
    return if inbox_id.blank?

    config = MigrationInbox.find_by(id: inbox_id)&.auto_assignment_config || {}
    config.slice(*RULE_KEYS).compact_blank
  end
end
