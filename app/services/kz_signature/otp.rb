# The 6-digit code that confirms the signer has the conversation's WhatsApp: sent as a
# message in the conversation (its text is hidden from the team once it went out,
# KzSignature::OtpRedactJob) and kept only as a digest. A new code waits a minute; a
# contract allows MAX_OTP_SENDS codes and each code MAX_OTP_ATTEMPTS tries, for
# OTP_VALID_MINUTES. The official WhatsApp only takes it inside its 24-hour window.
class KzSignature::Otp
  class Error < StandardError
    attr_reader :code

    def initialize(code)
      @code = code
      super(I18n.t("kz_signature.otp_errors.#{code}"))
    end
  end

  pattr_initialize :request

  def deliver!(http_request = nil)
    check_can_send!
    code = format('%06d', SecureRandom.random_number(1_000_000))
    message = send_code(code)
    request.update!(otp_digest: digest(code), otp_sent_at: Time.current, otp_sends: request.otp_sends + 1, otp_attempts: 0)
    request.record_event!('otp_sent', http_request, 'phone' => request.signer_phone)
    KzSignature::OtpRedactJob.set(wait: KzSignature::OtpRedactJob::FIRST_CHECK).perform_later(message.id)
  end

  def verify!(code, http_request = nil)
    check_can_verify!
    request.update!(otp_attempts: request.otp_attempts + 1)
    unless matches?(code)
      request.record_event!('otp_failed', http_request)
      raise Error, :wrong
    end

    request.update!(otp_verified_at: Time.current, otp_digest: nil)
    request.record_event!('otp_verified', http_request, 'phone' => request.signer_phone)
  end

  private

  def conversation
    request.conversation
  end

  def send_code(code)
    conversation.messages.create!(account: request.account, inbox: conversation.inbox, message_type: :outgoing,
                                  content: I18n.t('kz_signature.otp_message', code: code, contract: request.name))
  end

  def check_can_verify!
    raise Error, :expired if request.otp_digest.blank? || request.otp_sent_at < KzSignatureRequest::OTP_VALID_MINUTES.minutes.ago
    raise Error, :attempts if request.otp_attempts >= KzSignatureRequest::MAX_OTP_ATTEMPTS
  end

  def matches?(code)
    ActiveSupport::SecurityUtils.secure_compare(digest(code.to_s.gsub(/\D/, '')), request.otp_digest)
  end

  def check_can_send!
    raise Error, :limit if request.otp_sends >= KzSignatureRequest::MAX_OTP_SENDS
    raise Error, :wait if request.otp_sent_at && request.otp_sent_at > KzSignatureRequest::OTP_RESEND_SECONDS.seconds.ago
    raise Error, :window unless conversation.can_reply?
  end

  def digest(code)
    OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, "#{request.token}:#{code}")
  end
end
