# == Schema Information
#
# Table name: colleague_invitations
#
#  id              :bigint           not null, primary key
#  expires_at      :datetime         not null
#  responded_at    :datetime
#  status          :integer          default("pending"), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  conversation_id :bigint           not null
#  invitee_id      :bigint           not null
#  inviter_id      :bigint           not null
#
# Indexes
#
#  index_colleague_invitations_on_conversation_id_and_status  (conversation_id,status)
#  index_colleague_invitations_on_invitee_id_and_status       (invitee_id,status)
#  index_colleague_invitations_on_status_and_expires_at       (status,expires_at)
#

# "Convidar colega": an agent invites a colleague into a conversation. The colleague is warned
# at once and accepts (joining as a participant, to follow and help without taking it over)
# or declines; a pending invitation is cancelled by itself when the account's time runs out.
# Every step is noted in the conversation for the team and reaches both agents live.
class ColleagueInvitation < ApplicationRecord
  DEFAULT_MINUTES = 30
  EVENT = 'colleague_invitation.updated'.freeze

  belongs_to :account
  belongs_to :conversation
  belongs_to :inviter, class_name: 'User'
  belongs_to :invitee, class_name: 'User'

  enum :status, { pending: 0, accepted: 1, declined: 2, expired: 3, cancelled: 4 }

  scope :past_due, -> { pending.where(expires_at: ..Time.current) }

  before_validation :set_defaults, on: :create
  validate :invitee_is_someone_else, on: :create
  validate :not_invited_twice, on: :create

  after_create_commit :announce

  # The colleague joins as a participant and the conversation keeps them in its invited agents,
  # so it stays in their Andamento tab (marked as guest) while it is open
  def accept!
    respond!(:accepted) do
      participant = conversation.conversation_participants.find_or_initialize_by(user_id: invitee_id)
      participant.invited = true
      participant.save!
      conversation.add_invited_agent!(invitee_id)
    end
  end

  def decline!
    respond!(:declined)
  end

  def cancel!
    respond!(:cancelled)
  end

  def expire!
    respond!(:expired)
  end

  def push_data
    {
      id: id, account_id: account_id, status: status, expires_at: expires_at.to_i, conversation_id: conversation.display_id,
      contact_name: conversation.contact&.name, inviter: { id: inviter_id, name: inviter.available_name },
      invitee: { id: invitee_id, name: invitee.available_name }
    }
  end

  private

  def set_defaults
    self.account_id ||= conversation&.account_id
    minutes = account&.colleague_invite_minutes.presence || DEFAULT_MINUTES
    self.expires_at ||= minutes.to_i.minutes.from_now
  end

  def invitee_is_someone_else
    errors.add(:invitee, :invalid) if invitee_id == inviter_id
  end

  def not_invited_twice
    return unless conversation&.colleague_invitations&.pending&.exists?(invitee_id: invitee_id)

    errors.add(:invitee, :taken)
  end

  # Only a pending invitation changes; it is noted and both agents are told
  def respond!(new_status)
    unless pending?
      errors.add(:status, :invalid)
      raise ActiveRecord::RecordInvalid, self
    end

    transaction do
      yield if block_given?
      update!(status: new_status, responded_at: Time.current)
    end
    note_in_conversation
    broadcast
  end

  def announce
    note_in_conversation
    broadcast
  end

  def note_in_conversation
    content = I18n.with_locale(account.locale) do
      I18n.t("colleague_invitations.activity.#{status}", inviter: inviter.available_name, invitee: invitee.available_name)
    end
    conversation.messages.create!(account_id: account_id, inbox_id: conversation.inbox_id, message_type: :activity, content: content)
  end

  def broadcast
    tokens = [inviter.pubsub_token, invitee.pubsub_token]
    ActionCableBroadcastJob.perform_later(tokens, EVENT, push_data)
  end
end
