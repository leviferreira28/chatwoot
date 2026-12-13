# == Schema Information
#
# Table name: agent_pauses
#
#  id                   :bigint           not null, primary key
#  ended_at             :datetime
#  max_duration_minutes :integer
#  reason_name          :string           not null
#  started_at           :datetime         not null
#  team_ids             :bigint           default([]), not null, is an Array
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#  ended_by_id          :bigint
#  pause_reason_id      :bigint
#  user_id              :bigint           not null
#
# Indexes
#
#  index_agent_pauses_on_account_id_and_started_at            (account_id,started_at)
#  index_agent_pauses_on_account_id_and_user_id_and_ended_at  (account_id,user_id,ended_at)
#  index_agent_pauses_on_pause_reason_id                      (pause_reason_id)
#

# Audit record of an agent break. The reason name and time limit are copied from the
# pause reason when the pause starts, so later edits to the reason don't rewrite history.
# A pause can only be ended once and is never deleted.
class AgentPause < ApplicationRecord
  ENDING_ATTRIBUTES = %w[ended_at ended_by_id updated_at].freeze

  belongs_to :account
  belongs_to :user
  # Empty for the "Outro" reason the agent types (reason_name)
  belongs_to :pause_reason, optional: true
  belongs_to :ended_by, class_name: 'User', optional: true

  validates :reason_name, :started_at, presence: true
  validate :single_open_pause_per_agent, on: :create
  validate :only_ending_an_open_pause, on: :update

  before_destroy :prevent_destroy

  scope :open, -> { where(ended_at: nil) }

  # Agents on an open pause that covers this team, so distribution skips them for it.
  # A pause without teams covers every team, but it already marks the agent busy.
  def self.paused_user_ids_for_team(account_id, team_id)
    open.where(account_id: account_id).where(arel_table[:team_ids].contains([team_id])).pluck(:user_id)
  end

  def all_teams?
    team_ids.empty?
  end

  def duration_seconds(now = Time.current)
    ((ended_at || now) - started_at).to_i
  end

  def exceeded?(now = Time.current)
    max_duration_minutes.present? && duration_seconds(now) > max_duration_minutes.minutes.to_i
  end

  private

  def single_open_pause_per_agent
    return unless AgentPause.open.exists?(account_id: account_id, user_id: user_id)

    errors.add(:base, I18n.t('agent_pauses.errors.already_paused'))
  end

  def only_ending_an_open_pause
    return if ended_at_was.nil? && (changed - ENDING_ATTRIBUTES).empty?

    errors.add(:base, I18n.t('agent_pauses.errors.immutable'))
  end

  def prevent_destroy
    errors.add(:base, I18n.t('agent_pauses.errors.immutable'))
    throw :abort
  end
end
