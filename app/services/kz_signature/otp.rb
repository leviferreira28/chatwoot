# The 6-digit code that confirms the signer, on each channel the contract asks for: WhatsApp (a
# message in the conversation, its text hidden from the team once it went out,
# KzSignature::OtpRedactJob) and e-mail (KzSignatureMailer, to the contact's e-mail). Kept
# only as a digest, each channel with its own state. A new code waits a minute; a contract
# allows MAX_OTP_SENDS codes per channel and each code MAX_OTP_ATTEMPTS tries, for
# OTP_VALID_MINUTES. The official WhatsApp only takes it inside its 24-hour window.
class KzSignature::Otp
  class Error < StandardError
    attr_reader :code

    def initialize(code)
      @code = code
      super(I18n.t("kz_signature.otp_errors.#{code}"))
    end
  end

  PREFIXES = { 'whatsapp' => 'otp', 'email' => 'email_otp' }.freeze

  pattr_initialize :request, :channel

  # The request's column for a channel's code state (otp_sent_at, email_otp_sent_at...)
  def self.column(channel, name)
    "#{PREFIXES.fetch(channel)}_#{name}"
  end

  def deliver!(http_request = nil)
    check_can_send!
    code = format('%06d', SecureRandom.random_number(1_000_000))
    channel == 'email' ? send_email(code) : send_whatsapp(code)
    request.update!(column(:digest) => digest(code), column(:sent_at) => Time.current, column(:sends) => value(:sends) + 1,
                    column(:attempts) => 0)
    request.record_event!("#{event_prefix}otp_sent", http_request, destination)
  end

  def verify!(code, http_request = nil)
    check_can_verify!
    request.update!(column(:attempts) => value(:attempts) + 1)
    unless matches?(code)
      request.record_event!("#{event_prefix}otp_failed", http_request)
      raise Error, :wrong
    end

    request.update!(column(:verified_at) => Time.current, column(:digest) => nil)
    request.record_event!("#{event_prefix}otp_verified", http_request, destination)
  end

  private

  def column(name)
    self.class.column(channel, name)
  end

  def value(name)
    request.public_send(column(name))
  end

  # The WhatsApp events keep their first names (otp_sent...); the e-mail ones are email_otp_sent...
  def event_prefix
    channel == 'email' ? 'email_' : ''
  end

  def destination
    channel == 'email' ? { 'email' => request.signer_email } : { 'phone' => request.signer_phone }
  end

  def conversation
    request.conversation
  end

  def send_whatsapp(code)
    message = conversation.messages.create!(account: request.account, inbox: conversation.inbox, message_type: :outgoing,
                                            content: I18n.t('kz_signature.otp_message', code: code, contract: request.name))
    KzSignature::OtpRedactJob.set(wait: KzSignature::OtpRedactJob::FIRST_CHECK).perform_later(message.id)
  end

  # Sent now, not queued, so the code never sits in the job queue
  def send_email(code)
    KzSignatureMailer.with(account: request.account).otp_code(request, code).deliver_now
  end

  def check_can_verify!
    raise Error, :expired if value(:digest).blank? || value(:sent_at) < KzSignatureRequest::OTP_VALID_MINUTES.minutes.ago
    raise Error, :attempts if value(:attempts) >= KzSignatureRequest::MAX_OTP_ATTEMPTS
  end

  def matches?(code)
    ActiveSupport::SecurityUtils.secure_compare(digest(code.to_s.gsub(/\D/, '')), value(:digest))
  end

  def check_can_send!
    raise Error, :limit if value(:sends) >= KzSignatureRequest::MAX_OTP_SENDS
    raise Error, :wait if value(:sent_at) && value(:sent_at) > KzSignatureRequest::OTP_RESEND_SECONDS.seconds.ago

    check_channel!
  end

  # WhatsApp only inside its reply window; e-mail only with an address
  def check_channel!
    if channel == 'email'
      raise Error, :no_email if request.signer_email.blank?
    elsif !conversation.can_reply?
      raise Error, :window
    end
  end

  # The WhatsApp code keeps the digest it had before the e-mail code existed
  def digest(code)
    scope = channel == 'email' ? "#{request.token}:email" : request.token
    OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, "#{scope}:#{code}")
  end
end
