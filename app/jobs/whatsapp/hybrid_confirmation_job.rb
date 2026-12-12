# Checks, after the confirmation wait, that a message sent through the hybrid transport was
# echoed by Meta; if not, it goes out through the official API (Whatsapp::HybridSendService)
class Whatsapp::HybridConfirmationJob < ApplicationJob
  queue_as :high

  def perform(message)
    unconfirmed = message.with_lock do
      next false unless message.content_attributes['hybrid_state'] == Whatsapp::HybridSendService::AWAITING_ECHO

      message.update!(content_attributes: message.content_attributes.merge('hybrid_state' => 'resending'))
    end
    Whatsapp::HybridSendService.new(message: message).resend_unconfirmed if unconfirmed
  end
end
