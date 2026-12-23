# A contract model of the Assinatura KzChat: a .docx with {{variables}} (read when it is
# uploaded), the values that are the same in every contract of it and what the customer
# goes through to sign (options: código pelo WhatsApp; selfie, documento and the AI check
# come in the next stage).
class KzSignatureTemplate < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'kz_signature', label: :name, fields: { only: %w[name fixed_values options active] }

  OPTIONS = { 'otp' => true }.freeze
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
    OPTIONS.merge(options.to_h.slice(*OPTIONS.keys))
  end

  private

  def fixed_values_are_text
    return if fixed_values.is_a?(Hash) && fixed_values.all? { |variable, value| variable.present? && value.is_a?(String) }

    errors.add(:fixed_values, :invalid)
  end

  def options_known
    return if options.is_a?(Hash) && (options.keys - OPTIONS.keys).empty? && options.values.all? { |value| [true, false].include?(value) }

    errors.add(:options, :invalid)
  end
end
