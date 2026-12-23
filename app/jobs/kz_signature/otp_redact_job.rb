# Hides the verification code from the conversation once WhatsApp took the message, so the
# team never sees it: until the channel gives the message its id, it checks again a little
# later, and after MAX_CHECKS it hides it anyway.
class KzSignature::OtpRedactJob < ApplicationJob
  queue_as :high
  FIRST_CHECK = 10.seconds
  MAX_CHECKS = 12

  def perform(message_id, check = 1)
    message = Message.find_by(id: message_id)
    return if message.nil?
    return self.class.set(wait: FIRST_CHECK).perform_later(message_id, check + 1) if message.source_id.blank? && check < MAX_CHECKS

    I18n.with_locale(message.account.locale) { message.update!(content: I18n.t('kz_signature.otp_hidden')) }
  end
end
