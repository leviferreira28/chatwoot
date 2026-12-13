# Distribution settings stored in inbox.auto_assignment_config:
#   max_assignment_limit     - open conversations an agent can hold before auto assignment skips them
#   distribution_mode        - 'round_robin' (default), 'score' (lowest daily score), 'least_busy' (fewest open
#                              conversations now), 'balanced' (fewest received today) or 'weighted' (received
#                              today in proportion to each agent's weight in the team)
#   response_timeout_minutes - conversations the agent doesn't start ("Iniciar atendimento") within this time
#                              return to the queue
#   consecutive_assignment_limit - conversations in a row one agent can receive before the next agent gets one
#   accept_timeout_on_transfer - the time limit also applies to conversations transferred to an agent
module InboxAssignmentSettings
  extend ActiveSupport::Concern

  DISTRIBUTION_MODES = %w[round_robin score least_busy balanced weighted].freeze
  POSITIVE_INTEGER_SETTINGS = %w[max_assignment_limit response_timeout_minutes consecutive_assignment_limit].freeze

  included do
    validate :validate_assignment_distribution_settings
  end

  def max_assignment_limit
    auto_assignment_config['max_assignment_limit'].presence&.to_i
  end

  def response_timeout_minutes
    auto_assignment_config['response_timeout_minutes'].presence&.to_i
  end

  def consecutive_assignment_limit
    auto_assignment_config['consecutive_assignment_limit'].presence&.to_i
  end

  def accept_timeout_on_transfer?
    ActiveModel::Type::Boolean.new.cast(auto_assignment_config['accept_timeout_on_transfer']) == true
  end

  def distribution_mode
    auto_assignment_config['distribution_mode'].presence || 'round_robin'
  end

  def agent_ids_over_assignment_limit
    return [] if max_assignment_limit.blank?

    # Conversations on hold don't take a slot
    conversations.open
                 .not_on_hold
                 .where.not(assignee_id: nil)
                 .group(:assignee_id)
                 .having(Arel.star.count.gteq(max_assignment_limit))
                 .pluck(:assignee_id)
  end

  private

  def validate_assignment_distribution_settings
    POSITIVE_INTEGER_SETTINGS.each do |setting|
      value = auto_assignment_config[setting]
      next if value.blank?
      next if value.to_s.match?(/\A\d+\z/) && value.to_i.positive?

      errors.add(:auto_assignment_config, "#{setting} must be greater than 0")
    end

    distribution_mode = auto_assignment_config['distribution_mode']
    return if distribution_mode.blank? || DISTRIBUTION_MODES.include?(distribution_mode)

    errors.add(:auto_assignment_config, 'distribution_mode is invalid')
  end
end
