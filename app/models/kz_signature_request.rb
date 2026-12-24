# A contract sent for signature with the Assinatura KzChat: the PDF to sign (from a model or
# uploaded), the link's token, what the customer must go through, each step they took (the
# audit trail: when, IP, device) and, once signed, the PDF sealed with the company's A1.
# The verification code is kept only as a digest.
class KzSignatureRequest < ApplicationRecord
  STATUSES = %w[pending signing signed refused expired failed].freeze
  OPEN_STATUSES = %w[pending].freeze
  TOKEN_LENGTH = 32
  MAX_OTP_SENDS = 5
  MAX_OTP_ATTEMPTS = 5
  OTP_RESEND_SECONDS = 60
  OTP_VALID_MINUTES = 10

  belongs_to :account
  belongs_to :conversation
  belongs_to :contact, optional: true
  belongs_to :kz_signature_template, optional: true
  has_one_attached :original_pdf
  has_one_attached :signed_pdf
  has_one_attached :signature_image

  has_secure_token :token, length: TOKEN_LENGTH

  validates :name, :signer_name, :expires_at, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :latest_first, -> { order(created_at: :desc) }

  def open?
    OPEN_STATUSES.include?(status) && expires_at.future?
  end

  def otp_required?
    options.to_h['otp'] != false
  end

  def otp_done?
    !otp_required? || otp_verified_at.present?
  end

  # A step of the audit trail: what, when, from where
  def record_event!(event, request = nil, details = {})
    entry = { 'event' => event, 'at' => Time.current.iso8601 }
    if request
      entry['ip'] = request.remote_ip
      entry['user_agent'] = request.user_agent.to_s.first(300)
    end
    update!(events: events + [entry.merge(details.stringify_keys)])
  end

  def link_url
    "#{ENV.fetch('FRONTEND_URL', '')}/assinar##{token}"
  end
end
