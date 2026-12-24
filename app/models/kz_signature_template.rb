# A contract model of the KzSign: a .docx with {{variables}} (read when it is
# uploaded), the values that are the same in every contract of it and what the customer
# goes through to sign (options: codes by WhatsApp and by e-mail, the location, a drawn and/or
# typed signature, the document photo (from the camera or also the gallery) and a selfie; the AI
# check comes in the next stage).
class KzSignatureTemplate < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'kz_signature', label: :name, fields: { only: %w[name fixed_values options active] }

  OPTIONS = { 'whatsapp_code' => true, 'email_code' => false, 'location' => true, 'document_photo' => false,
              'document_upload' => true, 'selfie' => false, 'ai_check' => false,
              'ai_block' => false, 'draw' => true, 'type' => true }.freeze
  # Models and contracts saved before the e-mail code called the WhatsApp code "otp"
  LEGACY_OPTIONS = { 'otp' => 'whatsapp_code' }.freeze
  DOCX_TYPE = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'.freeze
  MAX_FILE_SIZE = 10.megabytes

  belongs_to :account
  has_many :kz_signature_requests, dependent: :nullify
  has_one_attached :file

  validates :name, presence: true, length: { maximum: 120 }
  # The kind of term the AI agents' gerar_contrato fills with this model (one model per kind)
  validates :ai_group, inclusion: { in: AgentToolSettingContracts::CONTRACT_GROUPS }, allow_blank: true
  before_save :release_ai_group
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

  # What is wrong with saved options (also the PDF options of KzSignatureSetting), or nil
  def self.options_problem(raw)
    known = raw.is_a?(Hash) && (raw.keys - OPTIONS.keys - LEGACY_OPTIONS.keys).empty?
    return I18n.t('kz_signature.errors.options.invalid') unless known && raw.values.all? { |value| [true, false].include?(value) }

    error = options_error(normalize_options(raw))
    error && I18n.t("kz_signature.errors.options.#{error}")
  end

  # Without a code the signer is not identified; without a way to sign there is no signature
  def self.options_error(settings)
    return :code unless settings['whatsapp_code'] || settings['email_code']
    return :signature_kind unless settings['draw'] || settings['type']

    nil
  end

  private

  # Marking a model for a kind of term takes it from the account's model that had it
  def release_ai_group
    self.ai_group = ai_group.presence
    return unless ai_group && will_save_change_to_ai_group?

    account.kz_signature_templates.where(ai_group: ai_group).where.not(id: id).find_each { |other| other.update!(ai_group: nil) }
  end

  def fixed_values_are_text
    return if fixed_values.is_a?(Hash) && fixed_values.all? { |variable, value| variable.present? && value.is_a?(String) }

    errors.add(:fixed_values, :invalid)
  end

  def options_known
    problem = self.class.options_problem(options)
    errors.add(:base, problem) if problem
  end
end
