# A contract sent for signature with the KzSign: the PDF to sign (from a model or
# uploaded), the link's token, what the customer must go through, each step they took (the
# audit trail: when, IP, device) and, once signed, the PDF sealed with the company's A1.
# The verification code is kept only as a digest.
class KzSignatureRequest < ApplicationRecord
  include KzContractCancel

  STATUSES = %w[pending signing signed refused expired failed canceled].freeze
  CODE_CHANNELS = %w[whatsapp email].freeze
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
  # The photos the model may ask for (KzSignature::Photos)
  has_one_attached :document_front
  has_one_attached :document_back
  has_one_attached :selfie

  has_secure_token :token, length: TOKEN_LENGTH
  # The key of the QR Code in the signed PDF (the ITI validator fetches the PDF with it)
  has_secure_token :verify_token, length: TOKEN_LENGTH

  validates :name, :signer_name, :expires_at, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :latest_first, -> { order(created_at: :desc) }
  # Contracts that still keep photos the identity check refused (in the team's notes or on the contract)
  scope :with_refused_photos, lambda {
    where(Arel::Nodes::InfixOperation.new('?|', arel_table[:identity_check], Arel::Nodes.build_quoted('{refused_notes,refused}')))
  }

  after_update_commit :purge_refused_photos_later, if: :finished_with_refused_photos?

  def finished_with_refused_photos?
    saved_change_to_status? && %w[pending signing].exclude?(status) && identity_check.keys.intersect?(%w[refused_notes refused])
  end

  def open?
    OPEN_STATUSES.include?(status) && expires_at.future?
  end

  def settings
    KzSignatureTemplate.normalize_options(options)
  end

  # The channels the signer must confirm a code on: WhatsApp, e-mail or both
  def code_channels
    CODE_CHANNELS.select { |channel| settings["#{channel}_code"] }
  end

  def code_done?(channel)
    public_send(KzSignature::Otp.column(channel, :verified_at)).present?
  end

  def codes_done?
    code_channels.all? { |channel| code_done?(channel) }
  end

  def location_required?
    settings['location']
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

  # The address in the QR Code: the ITI validator adds the access code printed beside it
  def verify_url
    "#{ENV.fetch('FRONTEND_URL', '')}/public/api/v1/kz_signature_checks/#{verify_token}"
  end

  # 8 characters (XXXX-XXXX) printed next to the QR Code, asked by the validator
  def access_code
    code = OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, "kz-verify:#{verify_token}").to_i(16).to_s(36).upcase
    "#{code[0, 4]}-#{code[4, 4]}"
  end

  def access_code?(given)
    ActiveSupport::SecurityUtils.secure_compare(given.to_s.upcase.delete('^A-Z0-9'), access_code.delete('-'))
  end

  private

  def purge_refused_photos_later
    KzSignature::RefusedPhotosPurgeJob.perform_later(id)
  end
end
