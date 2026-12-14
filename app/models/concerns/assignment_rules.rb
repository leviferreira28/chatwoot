# The distribution rules read the same way from a team (its distribution_config) and from an
# inbox (its auto_assignment_config, used for conversations with no team):
#   distribution_mode            - 'round_robin' (default), 'score' (lowest daily score), 'least_busy' (fewest
#                                  open conversations now), 'balanced' (fewest received today) or 'weighted'
#                                  (received today in proportion to each agent's weight in the team)
#   max_assignment_limit         - open conversations an agent can hold before the distribution skips them
#   response_timeout_minutes     - conversations the agent doesn't start ("Iniciar atendimento") within this
#                                  time return to the queue
#   accept_timeout_on_transfer   - the time limit also applies to conversations transferred to an agent
#   consecutive_assignment_limit - conversations in a row one agent can receive before the next agent gets one
module AssignmentRules
  DISTRIBUTION_MODES = %w[round_robin score least_busy balanced weighted].freeze
  POSITIVE_INTEGER_SETTINGS = %w[max_assignment_limit response_timeout_minutes consecutive_assignment_limit].freeze
  KEYS = (%w[distribution_mode accept_timeout_on_transfer] + POSITIVE_INTEGER_SETTINGS).freeze

  def max_assignment_limit
    assignment_rules['max_assignment_limit'].presence&.to_i
  end

  def response_timeout_minutes
    assignment_rules['response_timeout_minutes'].presence&.to_i
  end

  def consecutive_assignment_limit
    assignment_rules['consecutive_assignment_limit'].presence&.to_i
  end

  def accept_timeout_on_transfer?
    ActiveModel::Type::Boolean.new.cast(assignment_rules['accept_timeout_on_transfer']) == true
  end

  def distribution_mode
    assignment_rules['distribution_mode'].presence || 'round_robin'
  end

  private

  def validate_assignment_rules(attribute)
    POSITIVE_INTEGER_SETTINGS.each do |setting|
      value = assignment_rules[setting]
      next if value.blank?
      next if value.to_s.match?(/\A\d+\z/) && value.to_i.positive?

      errors.add(attribute, "#{setting} must be greater than 0")
    end

    mode = assignment_rules['distribution_mode']
    return if mode.blank? || DISTRIBUTION_MODES.include?(mode)

    errors.add(attribute, 'distribution_mode is invalid')
  end
end
