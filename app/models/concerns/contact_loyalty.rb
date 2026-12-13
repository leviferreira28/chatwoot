# Carteirização: an agent kept the customer for themselves when closing a conversation, so
# their next conversations go straight to that agent until the period set by the account ends
module ContactLoyalty
  extend ActiveSupport::Concern

  LOYALTY_KEY = 'kz_loyalty'.freeze

  def loyal_agent_id
    loyalty = additional_attributes.to_h[LOYALTY_KEY]
    return if loyalty.blank? || loyalty['until'].to_i <= Time.current.to_i

    loyalty['agent_id']
  end

  def keep_for_agent!(agent_id, until_time)
    update!(additional_attributes: additional_attributes.to_h.merge(LOYALTY_KEY => { 'agent_id' => agent_id, 'until' => until_time.to_i }))
  end
end
