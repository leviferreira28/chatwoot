class InternalChat::Message < ApplicationRecord
  include Rails.application.routes.url_helpers

  MAX_ATTACHMENTS = 10
  MAX_REACTION_LENGTH = 16
  REPLY_PREVIEW_LENGTH = 120

  belongs_to :room, class_name: 'InternalChat::Room'
  belongs_to :account
  belongs_to :sender, class_name: 'User', optional: true
  belongs_to :shared_conversation, class_name: 'Conversation', optional: true
  belongs_to :reply_to, class_name: 'InternalChat::Message', optional: true

  has_many_attached :files

  validate :has_something_to_show, unless: :deleted?
  validate :reply_in_same_room
  validate :shared_conversation_in_same_account
  validate :attachment_limit

  after_create_commit :touch_room

  def deleted?
    deleted_at.present?
  end

  # A deleted message keeps its place in the room ("mensagem apagada") without its content
  def soft_delete!
    files.purge_later
    update!(deleted_at: Time.current, content: nil, shared_conversation: nil, reactions: {}, mentioned_user_ids: [])
  end

  def edit!(new_content)
    update!(content: new_content, edited_at: Time.current)
  end

  # Adds the user's emoji, or takes it back when they already reacted with it
  def toggle_reaction!(user, emoji)
    users = Array(reactions[emoji])
    users = users.include?(user.id) ? users - [user.id] : users + [user.id]
    update!(reactions: reactions.merge(emoji => users).reject { |_emoji, ids| ids.empty? })
  end

  def push_event_data
    {
      id: id,
      room_id: room_id,
      content: content,
      created_at: created_at.to_i,
      sender: sender && { id: sender.id, name: sender.available_name, thumbnail: sender.avatar_url },
      attachments: deleted? ? [] : files.map { |file| attachment_data(file) },
      shared_conversation: shared_conversation_data,
      reply_to: reply_preview,
      reactions: reactions,
      mentioned_user_ids: mentioned_user_ids,
      edited_at: edited_at&.to_i,
      deleted: deleted?
    }
  end

  private

  def attachment_data(file)
    {
      id: file.id,
      filename: file.filename.to_s,
      content_type: file.content_type,
      byte_size: file.byte_size,
      url: url_for(file),
      thumbnail: file.image? && file.variable? ? url_for(file.representation(resize_to_limit: [400, 400])) : nil
    }
  end

  def reply_preview
    return if reply_to.nil?

    {
      id: reply_to.id, sender_name: reply_to.sender&.available_name, deleted: reply_to.deleted?,
      content: reply_to.content.to_s.truncate(REPLY_PREVIEW_LENGTH), has_attachments: reply_to.files.attached?
    }
  end

  def shared_conversation_data
    return if shared_conversation.nil?

    {
      id: shared_conversation.display_id,
      contact_name: shared_conversation.contact&.name,
      inbox_name: shared_conversation.inbox&.name,
      status: shared_conversation.status
    }
  end

  def has_something_to_show
    return if content.present? || shared_conversation_id.present? || files.attached?

    errors.add(:base, I18n.t('internal_chat.errors.empty_message'))
  end

  def reply_in_same_room
    return if reply_to.nil? || reply_to.room_id == room_id

    errors.add(:reply_to, I18n.t('internal_chat.errors.reply_not_found'))
  end

  def shared_conversation_in_same_account
    return if shared_conversation.nil? || shared_conversation.account_id == account_id

    errors.add(:shared_conversation, I18n.t('internal_chat.errors.conversation_not_found'))
  end

  def attachment_limit
    return if files.size <= MAX_ATTACHMENTS

    errors.add(:files, I18n.t('internal_chat.errors.too_many_files', count: MAX_ATTACHMENTS))
  end

  def touch_room
    room.update!(last_message_at: created_at)
  end
end
