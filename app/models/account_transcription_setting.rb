# == Schema Information
#
# Table name: account_transcription_settings
#
#  id                  :bigint           not null, primary key
#  api_key             :text
#  enabled             :boolean          default(FALSE), not null
#  language            :string           default("pt"), not null
#  model               :string           default("whisper-large-v3"), not null
#  transcribe_incoming :boolean          default(TRUE), not null
#  transcribe_outgoing :boolean          default(FALSE), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  account_id          :bigint           not null
#
# Indexes
#
#  index_account_transcription_settings_on_account_id  (account_id) UNIQUE
#

# Audio transcription with GroqCloud (Whisper), turned on by the account administrator
# for the customers' audios, the agents' audios or both.
class AccountTranscriptionSetting < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'transcription', label: ->(_record) { 'Transcrição' }

  MODELS = %w[whisper-large-v3 whisper-large-v3-turbo].freeze
  # Blank lets Whisper detect the language
  LANGUAGES = ['pt', 'en', 'es', ''].freeze

  belongs_to :account

  encrypts :api_key

  validates :account_id, uniqueness: true
  validates :model, inclusion: { in: MODELS }
  validates :language, inclusion: { in: LANGUAGES }
  validates :api_key, presence: true, if: :enabled?

  def transcribes?(message)
    return false unless enabled? && api_key.present?

    message.incoming? ? transcribe_incoming? : transcribe_outgoing?
  end
end
