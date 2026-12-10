FactoryBot.define do
  factory :account_transcription_setting do
    account
    enabled { true }
    transcribe_incoming { true }
    transcribe_outgoing { false }
    api_key { 'gsk_test' }
    language { 'pt' }
    model { 'whisper-large-v3' }
  end
end
