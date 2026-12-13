class AllowOtherReasonOnAgentPauses < ActiveRecord::Migration[7.1]
  # A pause with the "Outro" reason the agent types has no registered pause reason
  def change
    change_column_null :agent_pauses, :pause_reason_id, true
  end
end
