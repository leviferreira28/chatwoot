# KzNet's account settings and setting records, kept apart from the upstream Account.
module AccountKznet
  extend ActiveSupport::Concern
  # Monthly quality audit of the attendances (Relatórios › Auditoria); a concern, so it reaches
  # Account with this one
  include AccountQualityAudit

  included do
    # Changes to the account settings go to the audit (Auditoria)
    include KzAuditable
    # The tenant's plan: agents and channels it allows and the features it includes
    include AccountKzPlan
    # Contracts sent for signature (ZapSign and the KzSign)
    include AccountKzSignature
    include AccountAgentTools
    kz_audited screen: 'account', label: :name, account: :id, on: %i[create update],
               fields: { only: %w[name locale domain support_email auto_resolve_duration settings] }

    # How many resolved conversations the Fechados tab of the list loads
    store_accessor :settings, :closed_conversations_limit
    # Whether agents (not only administrators) may hand a conversation back to the bot, the
    # national holidays filled by themselves every year with the years already filled,
    # whether typed WhatsApp numbers drop the mobile ninth digit (Whatsapp::PhoneFormat), the
    # standard greeting (offered to the agent who takes a conversation; greeting_on_take leaves
    # it in the reply box when taking from Espera or Automação) and closing messages,
    # the store addresses agents send as a location, the close modes agents may use and whether
    # closing requires registering the conversation in HubSoft (otherwise only offered)
    store_accessor :settings, :agents_hand_to_bot, :auto_national_holidays, :national_holidays_years,
                   :whatsapp_strip_ninth_digit, :greeting_message, :greeting_on_take, :closing_message, :store_locations,
                   :agent_close_modes, :hubsoft_ticket_required
    # Carteirização: for how many days a customer kept by an agent goes back to them, and
    # whether agents (not only administrators) may keep customers
    store_accessor :settings, :loyalty_days, :agents_mark_loyalty
    # Whether the home page shows the message of the day (on unless false), and the minutes a
    # colleague has to accept an invitation into a conversation (blank: 30)
    store_accessor :settings, :daily_message_enabled, :colleague_invite_minutes

    has_many :team_holidays, dependent: :destroy_async
    has_many :call_logs, dependent: :destroy_async
    has_many :conversation_folders, dependent: :destroy_async
    has_many :appointments, dependent: :destroy_async
    has_many :colleague_invitations, dependent: :destroy_async
    has_many :permission_groups, dependent: :destroy_async
    has_many :meta_app_accounts, dependent: :destroy_async
    has_many :meta_apps, through: :meta_app_accounts
    has_many :credentials, dependent: :destroy_async
    has_many :credential_accounts, dependent: :destroy_async
    has_many :ai_feature_settings, dependent: :destroy_async
    has_many :knowledge_articles, dependent: :destroy_async
    has_many :mcp_servers, dependent: :destroy_async
    has_many :template_submissions, dependent: :destroy_async
    has_one :appearance, class_name: 'AccountAppearance', dependent: :destroy_async
    has_one :voip_setting, class_name: 'AccountVoipSetting', dependent: :destroy_async
    has_one :hubsoft_setting, class_name: 'AccountHubsoftSetting', dependent: :destroy_async
    has_one :transcription_setting, class_name: 'AccountTranscriptionSetting', dependent: :destroy_async
  end
end
