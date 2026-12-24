# A contract model of the KzSign: a .docx with {{variables}} (read when it is
# uploaded), the values that are the same in every contract of it and what the customer
# goes through to sign (options: codes by WhatsApp and by e-mail, the location, a drawn and/or
# typed signature; the document photo, the selfie and the AI check come in the next stage).
class KzSignatureTemplate < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'kz_signature', label: :name, fields: { only: %w[name fixed_values options active] }

  OPTIONS = { 'whatsapp_code' => true, 'email_code' => false, 'location' => false, 'draw' => true, 'type' => true }.freeze
  # Models and contracts saved before the e-mail code called the WhatsApp code "otp"
  LEGACY_OPTIONS = { 'otp' => 'whatsapp_code' }.freeze
  DOCX_TYPE = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'.freeze
  MAX_FILE_SIZE = 10.megabytes

  belongs_to :account
  has_many :kz_signature_requests, dependent: :nullify
  has_one_attached :file

  validates :name, presence: true, length: { maximum: 120 }
  validate :fixed_values_are_text
  validate :options_known

  scope :active, -> { where(active: true) }
  scope :by_name, -> { order(:name) }

  # The options with their defaults
  def settings
    self.class.normalize_options(options)
  end

  def self.normalize_options(raw)
    values = raw.to_h.stringify_keys
    LEGACY_OPTIONS.each { |old, current| values[current] = values[old] if values.key?(old) && !values.key?(current) }
    OPTIONS.merge(values.slice(*OPTIONS.keys))
  end

  # Without a code the signer is not identified; without a way to sign there is no signature
  def self.options_error(settings)
    return :code unless settings['whatsapp_code'] || settings['email_code']
    return :signature_kind unless settings['draw'] || settings['type']

    nil
  end

  private

  def fixed_values_are_text
    return if fixed_values.is_a?(Hash) && fixed_values.all? { |variable, value| variable.present? && value.is_a?(String) }

    errors.add(:fixed_values, :invalid)
  end

  def options_known
    known = options.is_a?(Hash) && (options.keys - OPTIONS.keys - LEGACY_OPTIONS.keys).empty?
    return errors.add(:options, :invalid) unless known && options.values.all? { |value| [true, false].include?(value) }

    error = self.class.options_error(settings)
    errors.add(:base, I18n.t("kz_signature.errors.options.#{error}")) if error
  end
end
