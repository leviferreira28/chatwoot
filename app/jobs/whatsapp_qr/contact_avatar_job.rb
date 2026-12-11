class WhatsappQr::ContactAvatarJob < ApplicationJob
  queue_as :purgable

  def perform(contact_id, inbox_id)
    contact = Contact.find_by(id: contact_id)
    return if contact.nil?

    WhatsappQr::ContactAvatarService.new(contact: contact, inbox: Inbox.find_by(id: inbox_id)).perform
  end
end
