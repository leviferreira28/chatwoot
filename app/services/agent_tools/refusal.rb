# A tool that cannot run with what it has (no customer identified, an invoice not listed):
# the agent gets the reason to act on, and it does not count as a failed attempt.
class AgentTools::Refusal < StandardError
  attr_reader :data

  def initialize(message, data = {})
    super(message)
    @data = data
  end
end
