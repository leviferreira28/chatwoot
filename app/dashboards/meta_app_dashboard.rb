require 'administrate/base_dashboard'

# Other Meta apps for the official WhatsApp (MetaApp): the Super Admin registers each one and
# picks the accounts that may create channels with it. The installation's own app, in
# Settings › WhatsApp, keeps serving every account.
class MetaAppDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    name: Field::String,
    app_id: Field::String,
    app_secret: Field::Password,
    configuration_id: Field::String,
    accounts: Field::HasMany,
    created_at: Field::DateTime,
    updated_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[id name app_id accounts].freeze

  SHOW_PAGE_ATTRIBUTES = %i[id name app_id configuration_id accounts created_at updated_at].freeze

  FORM_ATTRIBUTES = %i[name app_id app_secret configuration_id accounts].freeze

  COLLECTION_FILTERS = {}.freeze

  def display_resource(meta_app)
    meta_app.name
  end
end
