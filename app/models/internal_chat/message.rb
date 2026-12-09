class InternalChat::Message < ApplicationRecord
  include Rails.application.routes.url_helpers

  MAX_ATTACHMENTS = 10

  belongs_to :room, class_name: 'InternalChat::Room'
  belongs_to :account
  belongs_to :sender, class_name: 'User', optional: true
  belongs_to :shared_conversation, class_name: 'Conversation', optional: true

  has_many_attached :files

  validate :has_something_to_show
  validate :shared_conversation_in_same_account
  validate :attachment_limit

  after_create_commit :touch_room

  def push_event_data
    {
      id: id,
      room_id: room_id,
      content: content,
      created_at: created_at.to_i,
      sender: sender && { id: sender.id, name: sender.available_name, thumbnail: sender.avatar_url },
      attachments: files.map { |file| attachment_data(file) },
      shared_conversation: shared_conversation_data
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
