# "Fidelizar cliente": during a conversation, its agent marks the customer as theirs. When the
# conversation closes, the customer is kept for that agent for the account's loyalty_days
# (ContactLoyalty), so the distribution gives them the customer's next conversations.
module ConversationLoyalty
  extend ActiveSupport::Concern

  LOYALTY_MARK_KEY = 'loyalty_mark'.freeze

  included do
    before_save :keep_customer_for_agent, if: -> { will_save_change_to_status? && resolved? && loyalty_marked? }
  end

  def loyalty_marked?
    additional_attributes.is_a?(Hash) && additional_attributes.key?(LOYALTY_MARK_KEY)
  end

  def mark_loyalty!
    mark = { 'agent_id' => assignee_id, 'agent_name' => assignee&.available_name }
    update!(additional_attributes: additional_attributes.to_h.merge(LOYALTY_MARK_KEY => mark))
  end

  def unmark_loyalty!
    update!(additional_attributes: additional_attributes.except(LOYALTY_MARK_KEY)) if loyalty_marked?
  end

  private

  def keep_customer_for_agent
    agent_id = additional_attributes[LOYALTY_MARK_KEY]['agent_id']
    self.additional_attributes = additional_attributes.except(LOYALTY_MARK_KEY)
    days = account.loyalty_days.to_i
    return if days <= 0 || agent_id.blank? || contact.nil?

    contact.keep_for_agent!(agent_id, days.days.from_now)
  end
end
