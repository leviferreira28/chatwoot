# The AI call of the quality audit: the 12 criteria with their justifications need a longer
# answer than the usual chat completion, and reasoning models take longer to give it.
class QualityAudit::Completion < Credentials::ChatCompletion
  private

  def timeout_seconds
    180
  end

  def max_tokens
    4000
  end
end
