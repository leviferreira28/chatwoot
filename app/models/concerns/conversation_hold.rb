# An agent can put a conversation on hold while waiting on something outside the chat
# (the customer, a technician, another department). The conversation stays with the agent,
# but it doesn't count toward their simultaneous limit nor return to the queue on response
# timeout. The hold ends when the customer writes again, the conversation closes or moves
# to someone else.
module ConversationHold
  extend ActiveSupport::Concern

  HOLD_KEY = 'on_hold'.freeze
  REASON_MAX_LENGTH = 120

  included do
    before_save :drop_hold_on_close_or_transfer
  end

  class_methods do
    def not_on_hold
      held = Arel::Nodes::NamedFunction.new('jsonb_exists', [arel_table[:additional_attributes], Arel::Nodes.build_quoted(HOLD_KEY)])
      where(Arel::Nodes::NamedFunction.new('COALESCE', [held, Arel::Nodes.build_quoted(false)]).eq(false))
    end
  end

  def on_hold?
    additional_attributes.is_a?(Hash) && additional_attributes.key?(HOLD_KEY)
  end

  def put_on_hold!(reason:, user:)
    hold = { 'reason' => reason, 'at' => Time.current.to_i, 'by_id' => user.id, 'by_name' => user.available_name }
    update!(additional_attributes: additional_attributes.to_h.merge(HOLD_KEY => hold))
  end

  def release_hold!
    return unless on_hold?

    update!(additional_attributes: additional_attributes.except(HOLD_KEY))
  end

  private

  def drop_hold_on_close_or_transfer
    return unless on_hold?
    return unless (will_save_change_to_status? && !open?) || will_save_change_to_assignee_id?

    self.additional_attributes = additional_attributes.except(HOLD_KEY)
  end
end
