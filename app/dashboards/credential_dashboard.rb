require 'administrate/base_dashboard'

# Global credentials (Super Admin › Credenciais): API keys of the installation, shared with
# the accounts picked here, or used by the system itself (ElevenLabs for the spoken tour).
class CredentialDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    name: Field::String,
    provider: Field::Select.with_options(collection: Credential::PROVIDERS),
    api_key: Field::Password,
    base_url: Field::String,
    default_model: Field::String,
    voice_id: Field::String,
    shared_accounts: Field::HasMany.with_options(class_name: 'Account'),
    created_at: Field::DateTime,
    updated_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[id name provider default_model shared_accounts].freeze

  SHOW_PAGE_ATTRIBUTES = %i[id name provider base_url default_model voice_id shared_accounts created_at updated_at].freeze

  FORM_ATTRIBUTES = %i[name provider api_key base_url default_model voice_id shared_accounts].freeze

  COLLECTION_FILTERS = {}.freeze

  def display_resource(credential)
    credential.name
  end
end
