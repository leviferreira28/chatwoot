# Evolution Go instance tokens and the server key are encrypted at rest
RSpec.shared_context 'with Evolution Go encryption' do
  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('evolution-go-credentials-key-32!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end
end
