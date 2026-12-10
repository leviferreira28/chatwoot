# Unofficial WhatsApp instance tokens and server keys are encrypted at rest
RSpec.shared_context 'with WhatsApp QR encryption' do
  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('whatsapp-qr-credentials-key-32b!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end
end
