# KzSign of an account (Configuração › Integração › KzSign): the
# company's A1 certificate that seals the signed contracts (kept encrypted, with its
# password; only who it belongs to and its validity are shown), the RFC 3161 timestamp
# server and for how many days a signing link stays valid. Also the AI credential and model of
# the identity check (a model's "Verificar com IA" option), one that reads images.
class KzSignatureSetting < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'kz_signature', label: ->(_record) { I18n.t('kz_signature.audit_label') },
             fields: { only: %w[enabled certificate_subject certificate_expires_at tsa_url link_days ai_credential_id ai_model
                                     refused_photos_days] }

  # Free public RFC 3161 server, until an ICP-Brasil one is hired
  DEFAULT_TSA_URL = 'http://timestamp.digicert.com'.freeze
  LINK_DAYS = 1..30
  # For how many days the photos the identity check refused stay in the team's note
  REFUSED_PHOTOS_DAYS = 1..30
  # An A1 .pfx in base64 is well over the general 20,000-character limit of text columns
  MAX_CERTIFICATE_LENGTH = 100_000
  EXPIRY_WARNING_DAYS = 30
  # The services whose models read images (the identity check sends the document and the selfie)
  AI_PROVIDERS = %w[openai gemini anthropic openai_compatible].freeze

  encrypts :certificate, :certificate_password if Chatwoot.encryption_configured?

  belongs_to :account

  validates :account_id, uniqueness: true
  validates :link_days, inclusion: { in: LINK_DAYS }
  validates :refused_photos_days, inclusion: { in: REFUSED_PHOTOS_DAYS }
  validate :pdf_options_valid
  validate :ai_credential_available
  validates :certificate, length: { maximum: MAX_CERTIFICATE_LENGTH }
  validates :tsa_url, format: { with: %r{\Ahttps?://\S+\z} }, allow_blank: true

  def self.for(account)
    find_or_initialize_by(account: account)
  end

  # The account's (or a global one shared with it) AI credential of the identity check, or nil (off)
  def ai_credential
    return if ai_credential_id.blank?

    Credential.available_to(account).find_by(id: ai_credential_id, provider: AI_PROVIDERS)
  end

  # For the integration screen: the credential (when still available) and the model typed
  def ai_settings
    { ai_credential_id: ai_credential&.id, ai_model: ai_model, refused_photos_days: refused_photos_days }
  end

  # The model picked, or the credential's default
  def identity_model
    ai_model.presence || ai_credential&.default_model
  end

  def certificate?
    certificate.present? && certificate_password.present?
  end

  # Sending needs it turned on and a certificate still valid (a contract already sent is still
  # sealed while it is off)
  # What the customer goes through for a contract sent as a ready PDF (a model has its own)
  def pdf_settings
    KzSignatureTemplate.normalize_options(pdf_options)
  end

  def ready?
    enabled? && certificate? && certificate_expires_at.present? && certificate_expires_at.future?
  end

  # Contracts the certificate is still needed for: waiting for the customer or being sealed
  def contracts_in_progress
    account.kz_signature_requests.where(status: 'signing')
           .or(account.kz_signature_requests.where(status: 'pending', expires_at: Time.current..))
  end

  def certificate_bytes
    Base64.strict_decode64(certificate)
  end

  def timestamp_url
    tsa_url.presence || DEFAULT_TSA_URL
  end

  def expiring_soon?
    certificate_expires_at.present? && certificate_expires_at < EXPIRY_WARNING_DAYS.days.from_now
  end

  private

  def pdf_options_valid
    problem = KzSignatureTemplate.options_problem(pdf_options)
    errors.add(:base, problem) if problem
  end

  def ai_credential_available
    errors.add(:ai_credential_id, :invalid) if ai_credential_id.present? && ai_credential.nil?
  end
end
