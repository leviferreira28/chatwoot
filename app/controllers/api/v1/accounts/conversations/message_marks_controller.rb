# Pins one message at the top of the conversation and stars messages, for every agent
class Api::V1::Accounts::Conversations::MessageMarksController < Api::V1::Accounts::Conversations::BaseController
  MAX_STARRED = 100

  def create
    message = @conversation.messages.find(params.require(:message_id))
    attributes = (@conversation.additional_attributes || {}).dup
    if params.require(:kind) == 'pin'
      pin(attributes, message)
    else
      star(attributes, message)
    end
    @conversation.update!(additional_attributes: attributes)
    render json: attributes.slice('pinned_message_id', 'starred_message_ids')
  end

  private

  def active?
    ActiveModel::Type::Boolean.new.cast(params.fetch(:active, true))
  end

  def pin(attributes, message)
    attributes['pinned_message_id'] = active? ? message.id : nil
  end

  def star(attributes, message)
    starred = Array(attributes['starred_message_ids']) - [message.id]
    attributes['starred_message_ids'] = (active? ? [message.id, *starred] : starred).first(MAX_STARRED)
  end
end
