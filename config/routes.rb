Rails.application.routes.draw do
  # AUTH STARTS
  mount_devise_token_auth_for 'User', at: 'auth', controllers: {
    confirmations: 'devise_overrides/confirmations',
    passwords: 'devise_overrides/passwords',
    sessions: 'devise_overrides/sessions',
    token_validations: 'devise_overrides/token_validations',
    omniauth_callbacks: 'devise_overrides/omniauth_callbacks'
  }, via: [:get, :post]

  post 'resend_confirmation', to: 'auth/resend_confirmations#create'

  ## renders the frontend paths only if its not an api only server
  if ActiveModel::Type::Boolean.new.cast(ENV.fetch('CW_API_ONLY_SERVER', false))
    root to: 'api#index'
  else
    root to: 'dashboard#index'

    get '/app', to: 'dashboard#index'
    # Shareable install link for the Captain tools catalog; the dashboard picks the account and assistant
    get '/captain/toolsets/install', to: redirect(status: 302) { |_params, request|
      "/app/captain/toolsets/install?#{request.params.slice(:source).to_query}"
    }
    get '/app/*params', to: 'dashboard#index'
    get '/app/accounts/:account_id/settings/inboxes/new/twitter', to: 'dashboard#index', as: 'app_new_twitter_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/microsoft', to: 'dashboard#index', as: 'app_new_microsoft_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/instagram', to: 'dashboard#index', as: 'app_new_instagram_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/tiktok', to: 'dashboard#index', as: 'app_new_tiktok_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_twitter_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_email_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_instagram_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_tiktok_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_instagram_inbox_settings'
    get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_tiktok_inbox_settings'
    get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_email_inbox_settings'
    get '/app/accounts/:account_id/onboarding/inbox-setup', to: 'dashboard#index', as: 'app_onboarding_inbox_setup'

    resource :widget, only: [:show]
    namespace :survey do
      resources :responses, only: [:show]
    end
    resource :slack_uploads, only: [:show]
  end

  get '/health', to: 'health#show'
  # KzSign: the page of a signing link (/assinar#<token>; the part after # never
  # reaches the server, so the token stays out of the logs)
  get '/assinar', to: 'kz_signature_pages#show', as: :kz_signature_page
  get '/robots.txt', to: 'robots#show', format: false
  get '/api', to: 'api#index'
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      # ----------------------------------
      # start of account scoped api routes
      resources :accounts, only: [:create, :show, :update] do
        member do
          post :update_active_at
          get :cache_keys
        end

        scope module: :accounts do
          if ChatwootApp.enterprise?
            resources :monitors, only: [:index, :show, :create, :update, :destroy] do
              collection do
                post :preview
                get 'preview/:token', action: :preview_status
              end
              member do
                get :timeseries
                get :conversations
                post :retry_evaluations
                post :resume
              end
            end
          end
          namespace :actions do
            resource :contact_merge, only: [:create]
          end
          resource :bulk_actions, only: [:create]
          resource :onboarding, only: [:update] do
            get :help_center_generation
          end
          resources :agents, only: [:index, :create, :update, :destroy] do
            post :bulk_create, on: :collection
            resource :avatar, only: [:update, :destroy], controller: 'agents/avatars'
          end
          namespace :captain do
            resource :preferences, only: [:show, :update]
            resources :assistants do
              member do
                delete :avatar
                post :playground
                get :metrics
                get :faq_stats
                get :summary
                get :drilldown
              end
              resource :stats, only: [], controller: :assistant_stats do
                get :drilldown
                get :overview
                get :overview_summary
                get :resolution_flow
                get :resolution_trend
              end
              collection do
                get :tools
              end
              resources :inboxes, only: [:index, :create, :destroy], param: :inbox_id
              resources :scenarios do
                post :tool_suggestions, on: :collection
              end
            end
            resources :agent_sessions, only: [:show]
            resources :assistant_responses do
              get :drilldown, on: :member
            end
            resources :faq_suggestions, only: [:index, :show, :update] do
              post :approve, on: :member
              post :dismiss, on: :member
            end
            resources :message_reports, only: [:create]
            resources :bulk_actions, only: [:create]
            resources :copilot_threads, only: [:index, :create] do
              post :stop, on: :member
              resources :copilot_messages, only: [:index, :create]
            end
            resources :copilot_runs, only: [] do
              post :approve, on: :member
              post :reject, on: :member
            end
            resources :custom_tools do
              post :test, on: :collection
            end
            resources :mcp_servers, only: [:index, :show, :create, :update, :destroy] do
              post :discover, on: :collection
              member do
                get :live_tools
                get :authorization_url
                post :approve_tool
              end
            end
            resource :tools_manifest, only: [] do
              get :installed
              post :preview
              post :install
              delete :uninstall
            end
            resources :documents, only: [:index, :show, :create, :destroy] do
              post :sync, on: :member
              get :drilldown, on: :member
            end
            resource :tasks, only: [], controller: 'tasks' do
              post :rewrite
              post :summarize
              post :reply_suggestion
              post :follow_up
            end
          end
          resource :saml_settings, only: [:show, :create, :update, :destroy] do
            post :refresh
          end
          resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
            delete :avatar, on: :member
            post :reset_access_token, on: :member
            post :reset_secret, on: :member
          end
          resources :contact_inboxes, only: [] do
            collection do
              post :filter
            end
          end
          resources :assignable_agents, only: [:index]
          resource :audit_logs, only: [:show]
          resources :callbacks, only: [] do
            collection do
              post :register_facebook_page
              get :register_facebook_page
              post :facebook_pages
              post :reauthorize_page
            end
          end
          resources :canned_responses, only: [:index, :create, :update, :destroy]
          resources :pause_reasons, only: [:index, :create, :update]
          resource :sip_credential, only: [:show, :update, :destroy]
          resources :sip_extensions, only: [:index]
          resources :call_logs, only: [:index, :create] do
            get :recent, on: :collection
          end
          resources :team_holidays, only: [:index, :create, :update, :destroy] do
            collection do
              patch :national
              get :cities
            end
          end
          resource :appearance, only: [:show, :update]
          resource :hubsoft_setting, only: [:show, :update, :destroy] do
            post :test
          end
          resources :hubsoft, only: [] do
            collection do
              get :customers
              get :invoices
              post :trust_unlock
              get :status
              get :tickets
              get :ticket_types
              post :create_ticket
              post :update_ticket
              post :ticket_summary
              post :reboot_cpe
              post :send_invoice_pdf
            end
          end
          resources :zapsign, only: [:create], controller: 'zapsign' do
            collection do
              get :status
              get :templates
              get 'templates/:token', action: :template, as: :template
              get :documents
            end
            member do
              post :cancel
            end
          end
          resources :hubsoft_network, only: [] do
            collection do
              post :run
              post :pppoe
            end
          end
          resources :hubsoft_reports, only: [] do
            collection do
              get :connection_log
              get :paid_invoices
              post :viability
            end
          end
          resources :ai_agent_filters, only: [:index, :create, :update, :destroy]
          resources :ai_agents, only: [:index, :create, :update, :destroy] do
            member do
              post :avatar
              delete :avatar, action: :destroy_avatar
            end
            collection do
              get :templates
              post :render_template
              post :template_merge
              get :model_usage
              post :preview
              post :test_model
              patch :channels, action: :channels_update
            end
          end
          resources :service_reasons, only: [:index, :create, :update, :destroy] do
            collection do
              get :hubsoft_options
              post :import_template
            end
          end
          resources :agent_tools, only: [:index] do
            collection do
              patch :settings
              post :run
              get :runs
            end
          end
          resource :copilot_setting, only: [:show, :update, :destroy]
          resource :transcription_setting, only: [:show, :update, :destroy]
          resource :zapsign_setting, only: [:show, :update, :destroy] do
            post :test
          end
          # Relatórios › Auditoria: monthly quality audit of the attendances
          namespace :quality_audit do
            resource :setting, only: [:show, :update]
            resources :runs, only: [:index, :show, :create] do
              get :report, on: :member
            end
            resources :items, only: [:show]
          end
          resource :kz_signature_setting, only: [:show, :update, :destroy]
          resources :kz_signature_templates, only: [:index, :create, :update, :destroy]
          resources :kz_signatures, only: [:index, :create] do
            collection do
              get :status
              get :templates
              get 'templates/:id', action: :template, as: :template
              post :pdf_signer
            end
            member do
              post :cancel
              post :approve_identity
            end
          end
          resources :quick_conversations, only: [:create]
          resources :conversation_migrations, only: [:create]
          # KzNet: the Super Admin leaves the account before the support hour ends
          resource :support_access, only: [:destroy]
          resources :bulk_messages, only: [:create] do
            post :preview, on: :collection
          end
          resources :colleague_invitations, only: [:index] do
            member do
              post :accept
              post :decline
            end
          end
          resources :appointments, only: [:index, :create, :update, :destroy] do
            member do
              post :done
              post :remind_again
            end
          end
          resources :contact_duplicates, only: [:index] do
            post :merge_ninth_digit, on: :collection
          end
          resources :conversation_folders, only: [:index, :create, :update, :destroy] do
            member do
              post :conversations, action: :add_conversations
              delete :conversations, action: :remove_conversations
            end
          end
          resources :whatsapp_qr_inboxes, only: [:create]
          resources :whatsapp_qr_alerts, only: [:index]
          resource :voip_setting, only: [:show, :update, :destroy] do
            post :regenerate_webhook_token
          end
          namespace :internal_chat do
            resources :rooms, only: [:index, :show, :create, :update] do
              member do
                post :read
                post :typing
              end
              resources :messages, only: [:index, :create, :update, :destroy] do
                post :react, on: :member
              end
            end
          end
          resource :live_monitor, only: [:show], controller: 'live_monitor' do
            get :messages
            post :end_pause
            post :transfer
            post :distribute
          end
          resources :whatsapp_connections, only: [:index]
          resources :channel_sessions, only: [:index]
          resource :painel, only: [:show], controller: 'painel' do
            get :home
          end
          resources :conversation_returns, only: [:index]
          resource :meta_report, only: [:show]
          resources :audit_entries, only: [:index]
          resources :permission_groups, only: [:index, :create, :update, :destroy]
          resources :template_submissions, only: [:index, :create] do
            collection do
              post :draft
              post :remove
            end
          end
          resources :credentials, only: [:index, :create, :update, :destroy] do
            post :test, on: :member
            get :models, on: :member
            post :preview_models, on: :collection
          end
          resources :ai_feature_settings, only: [:index, :update, :destroy]
          resource :assistant, only: [], controller: 'assistant' do
            get :status
            post :chat
            post :execute
            get :tools
          end
          resources :knowledge_articles, only: [:index, :create, :update, :destroy] do
            post :refresh, on: :member
            post :import, on: :collection
            post :bulk_delete, on: :collection
          end
          resources :mcp_servers, only: [:index, :create, :update, :destroy] do
            post :sync, on: :member
          end
          resource :voice, only: [:create], controller: 'voice'
          resources :access_logs, only: [:index]
          resources :agent_pauses, only: [:index, :create] do
            collection do
              get :current
              get :active
            end
            member do
              post :finish
            end
          end
          resources :automation_rules, only: [:index, :create, :show, :update, :destroy] do
            post :clone
          end
          resources :macros, only: [:index, :create, :show, :update, :destroy] do
            post :execute, on: :member
          end
          resources :sla_policies, only: [:index, :create, :show, :update, :destroy]
          resources :custom_roles, only: [:index, :create, :show, :update, :destroy]
          resources :agent_capacity_policies, only: [:index, :create, :show, :update, :destroy] do
            scope module: :agent_capacity_policies do
              resources :users, only: [:index, :create, :destroy]
              resources :inbox_limits, only: [:create, :update, :destroy]
            end
          end
          resources :campaigns, only: [:index, :create, :show, :update, :destroy] do
            if ChatwootApp.enterprise?
              get 'analytics/metrics', to: 'campaigns/analytics#metrics'
              get 'analytics/contacts', to: 'campaigns/analytics#contacts'
            end
          end
          resources :dashboard_apps, only: [:index, :show, :create, :update, :destroy]
          namespace :channels do
            resource :twilio_channel, only: [:create]
          end
          resources :conversations, only: [:index, :create, :show, :update, :destroy] do
            collection do
              get :meta
              get :search
              get :unread_counts, to: 'conversations/unread_counts#index'
              post :filter
            end
            scope module: :conversations do
              resources :campaign_history, only: [:index] if ChatwootApp.enterprise?
              resources :messages, only: [:index, :create, :destroy, :update] do
                post :auto_translate, on: :collection if ChatwootApp.enterprise?
                member do
                  post :translate
                  post :retry
                end
              end
              resource :contact_info_request, only: [:show, :create]
              resources :assignments, only: [:create]
              resources :labels, only: [:create, :index]
              resource :participants, only: [:show, :create, :update, :destroy]
              resources :colleague_invitations, only: [:index, :create, :destroy]
              resource :direct_uploads, only: [:create]
              resource :draft_messages, only: [:show, :update, :destroy]
              resource :inbox_transfer, only: [:create]
              resources :scheduled_messages, only: [:index, :create, :destroy]
              resource :forward, only: [:create]
              resource :hold, only: [:create, :destroy]
              resource :callback, only: [:destroy]
              resource :queue_return, only: [:create]
              resource :acceptance, only: [:create]
              resource :loyalty_mark, only: [:create, :destroy]
              resources :ai_logs, only: [:index, :create]
              resource :message_marks, only: [:create]
              resource :message_search, only: [:show]
              resource :recurrence, only: [:show]
              resource :ask_ai, only: [:create], controller: 'ask_ai'
              resource :suggestions, only: [] do
                get :labels
                get :priority
              end
            end
            member do
              post :mute
              post :unmute
              post :transcript
              post :toggle_status
              post :toggle_priority
              post :toggle_typing_status
              post :update_last_seen
              post :unread
              post :custom_attributes
              post :destroy_custom_attributes
              get :attachments
              get :inbox_assistant
              get :reporting_events if ChatwootApp.enterprise?
            end
          end

          resources :search, only: [:index] do
            collection do
              get :conversations
              get :messages
              get :contacts
              get :articles
            end
          end

          resources :companies, only: [:index, :show, :create, :update, :destroy] do
            collection do
              get :search
            end
            member do
              post :destroy_custom_attributes
              delete :avatar
            end
            scope module: :companies do
              resources :contacts, only: [:index, :create, :destroy] do
                collection do
                  get :search
                end
              end
              resources :conversations, only: [:index] do
                collection do
                  post :filter
                end
              end
              resources :notes, only: [:index]
              resource :enrichment, only: [:create] if ChatwootApp.enterprise?
            end
          end
          resources :contacts, only: [:index, :show, :update, :create, :destroy] do
            collection do
              get :active
              get :search
              post :filter
              post :import
              post :export
            end
            member do
              get :contactable_inboxes
              post :destroy_custom_attributes
              delete :avatar
            end
            scope module: :contacts do
              resources :conversations, only: [:index]
              resources :contact_inboxes, only: [:create]
              resources :labels, only: [:create, :index]
              resources :notes
              get :attachments, to: 'attachments#index'
              post :call, on: :member, to: 'calls#create' if ChatwootApp.enterprise?
            end
          end
          resources :data_exports, only: [:index, :show, :create] do
            post :preview, on: :collection
            post :retry, on: :member
            member do
              get :download
              post :rerun
            end
          end
          resources :data_imports, only: [:index, :show, :create] do
            collection do
              post :validate_source
            end
            member do
              post :start
              post :retry, action: :retry_import
              post :abandon
              get :error_logs
              get :skip_logs
              get :rejected_rows
            end
          end
          resources :csat_survey_responses, only: [:index] do
            collection do
              get :metrics
              get :download
            end
            member do
              patch :update if ChatwootApp.enterprise?
            end
          end
          resources :applied_slas, only: [:index] do
            collection do
              get :metrics
              get :download
            end
          end
          resources :reporting_events, only: [:index] if ChatwootApp.enterprise?

          if ChatwootApp.enterprise?
            resources :calls, only: [:index]
            resources :whatsapp_calls, only: [:show] do
              member do
                post :accept
                post :reject
                post :dismiss
                post :terminate
                post :upload_recording
              end
              collection do
                post :initiate
              end
            end
          end

          resources :custom_attribute_definitions, only: [:index, :show, :create, :update, :destroy]
          resources :custom_filters, only: [:index, :show, :create, :update, :destroy]
          resource :branded_email_layout, only: [:show, :update]
          resources :inboxes, only: [:index, :show, :create, :update, :destroy] do
            get :assignable_agents, on: :member
            get :campaigns, on: :member
            get :agent_bot, on: :member
            get :message_templates, on: :member
            post :set_agent_bot, on: :member
            delete :avatar, on: :member
            post :sync_templates, on: :member
            put :whatsapp_business_management_token, on: :member
            get :health, on: :member
            post :register_webhook, on: :member
            post :reset_secret, on: :member
            post :rotate_hmac_token, on: :member
            if ChatwootApp.enterprise?
              resource :conference, only: %i[create destroy], controller: 'conference' do
                get :token, on: :member
                post :dismiss, on: :member
                patch :hold, on: :member
              end
              post :enable_whatsapp_calling, on: :member
              post :disable_whatsapp_calling, on: :member
              post :set_inbound_calls, on: :member
              post :set_call_recording, on: :member
              post :set_whatsapp_callback_permission, on: :member
              resources :call_announcements, only: [:update], param: :kind, controller: 'inboxes/call_announcements'
              resource :call_routing, only: [:update], controller: 'inboxes/call_routings'
              resource :whatsapp_call_hours, only: [:show, :update], controller: 'inboxes/whatsapp_call_hours'
            end

            resource :whatsapp_qr_connection, only: [:show], controller: 'inboxes/whatsapp_qr_connections' do
              post :connect
              post :pairing_code
              delete :logout
            end
            resource :hybrid_mode, only: [:show, :update], controller: 'inboxes/hybrid_modes'
            resource :activation, only: [:update], controller: 'inboxes/activations'
            resource :archive, only: [:update], controller: 'inboxes/archives'
            resource :teams, only: [:update], controller: 'inboxes/teams'
            resource :conversation_migration, only: [:create], controller: 'inboxes/conversation_migrations'

            resource :csat_template, only: [:show, :create], controller: 'inbox_csat_templates' do
              post :analyze, on: :collection
            end
          end

          resources :inbox_members, only: [:create, :show], param: :inbox_id do
            collection do
              delete :destroy
              patch :update
            end
          end
          resources :labels, only: [:index, :show, :create, :update, :destroy]

          resources :notifications, only: [:index, :update, :destroy] do
            collection do
              post :read_all
              get :unread_count
              post :destroy_all
            end
            member do
              post :snooze
              post :unread
            end
          end
          resource :notification_settings, only: [:show, :update]

          resources :teams do
            resources :team_members, only: [:index, :create] do
              collection do
                delete :destroy
                patch :update
              end
            end
          end

          # Assignment V2 Routes
          resources :assignment_policies do
            resources :inboxes, only: [:index, :create, :destroy], module: :assignment_policies
          end

          resources :inboxes, only: [] do
            resource :assignment_policy, only: [:show, :create, :destroy], module: :inboxes
          end

          namespace :twitter do
            resource :authorization, only: [:create]
          end

          namespace :microsoft do
            resource :authorization, only: [:create]
          end

          namespace :google do
            resource :authorization, only: [:create]
          end

          namespace :instagram do
            resource :authorization, only: [:create]
            post 'accounts', to: 'connections#accounts'
            resources :connections, only: [:create]
          end

          namespace :tiktok do
            resource :authorization, only: [:create]
          end

          namespace :notion do
            resource :authorization, only: [:create]
          end

          namespace :whatsapp do
            resource :authorization, only: [:create]
            resources :meta_apps, only: [:index]
            post 'manual/preview', to: 'manual_setup#preview'
            post 'manual/connect', to: 'manual_setup#connect'
            get 'manual/:inbox_id/webhook_status', to: 'manual_setup#webhook_status'
            post 'manual/:inbox_id/setup_webhook', to: 'manual_setup#setup_webhook'
          end

          resources :webhooks, only: [:index, :create, :update, :destroy]
          namespace :integrations do
            resource :stripe, controller: 'stripe', only: [:show, :destroy] do
              post :auth
              get :customer
            end
            resources :apps, only: [:index, :show]
            resources :hooks, only: [:show, :create, :update, :destroy] do
              member do
                post :process_event
              end
            end
            resource :slack, only: [:create, :update, :destroy], controller: 'slack' do
              member do
                get :list_all_channels
              end
            end
            resource :dyte, controller: 'dyte', only: [] do
              collection do
                post :create_a_meeting
                post :add_participant_to_meeting
              end
            end
            resource :shopify_storefront_widget, only: [:show, :update]
            resource :shopify_custom_app, controller: 'shopify_custom_apps', only: [:show, :create, :update, :destroy]
            resource :shopify, controller: 'shopify', only: [:destroy] do
              collection do
                post :auth
                post :complete_install
                get :orders
              end
            end
            resource :linear, controller: 'linear', only: [] do
              collection do
                delete :destroy
                get :teams
                get :team_entities
                post :create_issue
                post :link_issue
                post :unlink_issue
                get :search_issue
                get :linked_issues
              end
            end
            resource :notion, controller: 'notion', only: [] do
              collection do
                delete :destroy
              end
            end
          end
          resources :portals do
            member do
              patch :archive
              delete :logo
              delete :remove_locale
              post :send_instructions
              get :ssl_status
            end
            resources :categories do
              post :reorder, on: :collection
            end
            namespace :articles do
              resource :bulk_actions, only: [] do
                post :translate
                patch :update_status
                patch :update_category
                delete :delete_articles
              end
            end
            resources :articles do
              post :reorder, on: :collection
              get :preview_token, on: :member
            end
          end

          resources :upload, only: [:create]
        end
      end
      # end of account scoped api routes
      # ----------------------------------

      namespace :integrations do
        resources :webhooks, only: [:create]
      end

      # Frontend API endpoint to trigger SAML authentication flow
      post 'auth/saml_login', to: 'auth#saml_login'

      resources :whatsapp_qr_servers, only: [:index, :update, :destroy] do
        member do
          post :test
          get :license
          post :license_register
        end
      end

      resource :profile, only: [:show, :update] do
        delete :avatar, on: :collection
        member do
          post :availability
          post :auto_offline
          post :work_preferences
          put :set_active_account
          post :resend_confirmation
          post :reset_access_token
        end

        # MFA routes
        scope module: 'profile' do
          resource :mfa, controller: 'mfa', only: [:show, :create, :destroy] do
            post :verify
            post :backup_codes
          end
          resources :sessions, only: [:index, :destroy]
          resource :trusted_devices, only: [:destroy]
        end
      end

      resource :notification_subscriptions, only: [:create, :destroy]

      namespace :widget do
        resource :direct_uploads, only: [:create]
        resource :config, only: [:create]
        resources :campaigns, only: [:index]
        resources :events, only: [:create]
        resources :messages, only: [:index, :create, :update]
        resources :conversations, only: [:index, :create] do
          collection do
            post :destroy_custom_attributes
            post :set_custom_attributes
            post :update_last_seen
            post :toggle_typing
            post :transcript
            get  :toggle_status
          end
        end
        resource :contact, only: [:show, :update] do
          collection do
            post :destroy_custom_attributes
            patch :set_user
          end
        end
        resources :inbox_members, only: [:index]
        resources :labels, only: [:create, :destroy]
        namespace :integrations do
          resource :dyte, controller: 'dyte', only: [] do
            collection do
              post :add_participant_to_meeting
            end
          end
        end
      end
    end

    namespace :v2 do
      resources :accounts, only: [:create] do
        scope module: :accounts do
          resources :summary_reports, only: [] do
            collection do
              get :agent
              get :team
              get :inbox
              get :label
              get :channel
            end
          end
          resources :reports, only: [:index] do
            collection do
              get :summary
              get :bot_summary
              get :agents
              get :inboxes
              get :labels
              get :teams
              get :conversations
              get :conversations_summary
              get :conversation_traffic
              get :drilldown
              get :bot_metrics
              get :inbox_label_matrix
              get :first_response_time_distribution
              get :outgoing_messages_count
            end
          end
          resource :year_in_review, only: [:show]
          resources :live_reports, only: [] do
            collection do
              get :conversation_metrics
              get :grouped_conversation_metrics
            end
          end
        end
      end
    end
  end

  if ChatwootApp.enterprise?
    namespace :enterprise, defaults: { format: 'json' } do
      namespace :api do
        namespace :v1 do
          resources :accounts do
            member do
              post :reconnect_shopify, to: 'shopify#reconnect_shopify'
              get :billing_summary
              post :checkout
              post :subscription
              post :select_billing_currency
              get :limits
              post :toggle_deletion
              post :topup_checkout
              get :topup_options
              get :legal_compliance
            end
          end
        end
      end

      post 'webhooks/stripe', to: 'webhooks/stripe#process_payload'
      post 'webhooks/firecrawl', to: 'webhooks/firecrawl#process_payload'
    end
  end

  # ----------------------------------------------------------------------
  # Routes for platform APIs
  namespace :platform, defaults: { format: 'json' } do
    namespace :api do
      namespace :v1 do
        resources :users, only: [:create, :show, :update, :destroy] do
          member do
            get :login
            post :token
          end
        end
        resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
          delete :avatar, on: :member
        end
        resources :accounts, only: [:index, :create, :show, :update, :destroy] do
          resources :account_users, only: [:index, :create] do
            collection do
              delete :destroy
            end
          end
          resources :email_channel_migrations, only: [:create]
        end
      end
    end
  end

  # ----------------------------------------------------------------------
  # Routes for inbox APIs Exposed to contacts
  namespace :public, defaults: { format: 'json' } do
    namespace :api do
      namespace :v1 do
        resources :inboxes do
          scope module: :inboxes do
            resources :contacts, only: [:create, :show, :update] do
              resources :conversations, only: [:index, :create, :show] do
                member do
                  post :toggle_status
                  post :toggle_typing
                  post :update_last_seen
                end

                resources :messages, only: [:index, :create, :update]
              end
            end
          end
        end

        resources :csat_survey, only: [:show, :update]
        # The signing link's token goes in the X-Signature-Token header, never in a URL
        resource :kz_signature, only: [:show] do
          get :document
          post :otp
          post :verify
          post :photo
          post :document_type
          post :sign
          post :refuse
        end
        # The QR Code of a signed contract, for the ITI validator (asks for the access code)
        resources :kz_signature_checks, only: [:show] do
          get :document, on: :member
        end
      end
    end
  end

  get 'hc/:slug', to: 'public/api/v1/portals#show'
  get 'hc/:slug/sitemap.xml', to: 'public/api/v1/portals#sitemap'
  get 'hc/:slug/:locale', to: 'public/api/v1/portals#show', as: :public_portal_locale
  get 'hc/:slug/:locale/search', to: 'public/api/v1/portals/search#index', as: :portal_search
  get 'hc/:slug/:locale/articles', to: 'public/api/v1/portals/articles#index', as: :public_portal_articles
  get 'hc/:slug/:locale/categories', to: 'public/api/v1/portals/categories#index'
  get 'hc/:slug/:locale/categories/:category_slug', to: 'public/api/v1/portals/categories#show', as: :public_portal_category
  get 'hc/:slug/:locale/categories/:category_slug/articles', to: 'public/api/v1/portals/articles#index'
  get 'hc/:slug/articles/:article_slug.png', to: 'public/api/v1/portals/articles#tracking_pixel'
  get 'hc/:slug/articles/:article_slug.md', to: 'public/api/v1/portals/articles#show_markdown', as: :public_portal_article_markdown,
                                            defaults: { format: :md }
  get 'hc/:slug/articles/:article_slug', to: 'public/api/v1/portals/articles#show', as: :public_portal_article

  # ----------------------------------------------------------------------
  # Used in mailer templates
  scope path: 'app', as: 'app' do
    resources :accounts, only: [:show] do
      resources :conversations, only: [:show]
    end
  end

  # ----------------------------------------------------------------------
  # Routes for channel integrations
  mount Integrations::Facebook::WebhookServer, at: 'bot'
  get 'webhooks/twitter', to: 'api/v1/webhooks#twitter_crc'
  post 'webhooks/twitter', to: 'api/v1/webhooks#twitter_events'
  post 'webhooks/line/:line_channel_id', to: 'webhooks/line#process_payload'
  post 'webhooks/telegram/:bot_token', to: 'webhooks/telegram#process_payload'
  post 'webhooks/zapsign/:account_id', to: 'webhooks/zapsign#process_payload'
  post 'webhooks/sms/:phone_number', to: 'webhooks/sms#process_payload'
  post 'webhooks/voip', to: 'webhooks/voip#process_payload'
  post 'webhooks/whatsapp_qr', to: 'webhooks/whatsapp_qr#process_payload'
  get 'webhooks/whatsapp_qr/license/:state', to: 'webhooks/whatsapp_qr_licenses#show', as: :webhooks_whatsapp_qr_license
  get 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#verify'
  post 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#process_payload'
  get 'webhooks/instagram', to: 'webhooks/instagram#verify'
  post 'webhooks/instagram', to: 'webhooks/instagram#events'
  post 'webhooks/tiktok', to: 'webhooks/tiktok#events'
  post 'webhooks/shopify/accounts/:account_id', to: 'webhooks/shopify#events'
  post 'webhooks/stripe_app', to: 'webhooks/stripe_app#events'
  post 'webhooks/shopify', to: 'webhooks/shopify#events'

  namespace :twitter do
    resource :callback, only: [:show]
  end

  namespace :stripe do
    resource :callback, only: [:show]
  end
  namespace :linear do
    resource :callback, only: [:show]
  end

  namespace :shopify do
    get 'accounts/:account_id/callback', to: 'custom_callbacks#show'
    resource :callback, only: [:show]
  end

  namespace :twilio do
    resources :callback, only: [:create]
    resources :delivery_status, only: [:create]

    if ChatwootApp.enterprise?
      post 'voice/call/:phone', to: 'voice#call_twiml', as: :voice_call
      get 'voice/wait/:phone', to: 'voice#wait_twiml', as: :voice_wait
      get 'voice/resume/:phone', to: 'voice#resume_twiml', as: :voice_resume
      post 'voice/status/:phone', to: 'voice#status', as: :voice_status
      post 'voice/conference_status/:phone', to: 'voice#conference_status', as: :voice_conference_status
      post 'voice/recording_status/:phone', to: 'voice#recording_status', as: :voice_recording_status
    end
  end

  get 'microsoft/callback', to: 'microsoft/callbacks#show'
  get 'google/callback', to: 'google/callbacks#show'
  get 'instagram/callback', to: 'instagram/callbacks#show'
  get 'tiktok/callback', to: 'tiktok/callbacks#show'
  get 'notion/callback', to: 'notion/callbacks#show'
  get 'captain/mcp/callback', to: 'captain/mcp_callbacks#show' if ChatwootApp.enterprise?
  # ----------------------------------------------------------------------
  # Routes for external service verifications
  get '.well-known/assetlinks.json' => 'android_app#assetlinks'
  get '.well-known/apple-app-site-association' => 'apple_app#site_association'
  get '.well-known/microsoft-identity-association.json' => 'microsoft#identity_association'
  get '.well-known/cf-custom-hostname-challenge/:id', to: 'custom_domains#verify'

  # ----------------------------------------------------------------------
  # Internal Monitoring Routes
  require 'sidekiq/web'
  require 'sidekiq/cron/web'

  # KzNet: plans on the public pricing page and the short address of that page
  get 'api/v1/kz_plans', to: 'api/v1/kz_plans#index'
  get 'precos', to: redirect('/app/precos')
  # KzNet: web app manifest with the app icon set in the Super Admin panel
  get 'kz_manifest', to: 'kz_manifests#show', defaults: { format: :json }

  devise_for :super_admins, path: 'super_admin', controllers: { sessions: 'super_admin/devise/sessions' },
                            skip: [:passwords, :registrations, :confirmations]
  devise_scope :super_admin do
    get 'super_admin/logout', to: 'super_admin/devise/sessions#destroy'
    namespace :super_admin do
      root to: 'dashboard#index'

      resource :app_config, only: [:show, :create]
      resource :voice_test, only: [:create]
      resource :user_diagnostics, only: [:show, :create] do
        post :destroy_subscriptions, on: :collection
      end

      # order of resources affect the order of sidebar navigation in super admin
      resources :accounts, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        post :seed, on: :member
        post :reset_cache, on: :member
        # KzNet: enters the account as support, after the two-factor code
        post :support_access, on: :member
        # KzNet: puts the account on a plan (Super Admin › Planos)
        post :apply_plan, on: :member
        # KzNet: ends the free trial and keeps the account active (the customer paid)
        post :release_trial, on: :member
      end
      # KzNet: plans for the tenants
      resources :kz_plans, except: [:show]
      resources :users, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        delete :avatar, on: :member, action: :destroy_avatar
        post :resend_confirmation, on: :member
        post :impersonate, on: :member
        post :impersonation_link, on: :member
        post :check_email_suppression, on: :member
        post :clear_email_suppression, on: :member
        post :send_test_email, on: :member
      end

      resources :access_tokens, only: [:index, :show]
      resources :installation_configs, only: [:index, :new, :create, :show, :edit, :update]
      resources :agent_bots, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        delete :avatar, on: :member, action: :destroy_avatar
      end
      resources :platform_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
      resources :meta_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
      resources :credentials, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        post :test, on: :member
      end
      resources :platform_banners
      # KzNet: the installation's sign-in page and app icon
      resource :login_appearance, only: [:show, :update]
      # KzNet: the installation's mail server (Configurações › E-mail do sistema)
      resource :smtp_setting, only: [:show, :update] do
        post :test
      end
      # KzNet: backup of the media files to an S3 bucket
      resource :media_backup_setting, only: [:show, :update] do
        post :test
        post :run
      end
      resource :instance_status, only: [:show]

      resources :search, only: [] do
        collection do
          get :accounts
          get :users
        end
      end

      resource :settings, only: [:show] do
        get :refresh, on: :collection
      end

      # resources that doesn't appear in primary navigation in super admin
      resources :account_users, only: [:new, :create, :show, :destroy]
    end
    authenticated :super_admin do
      mount Sidekiq::Web => '/monitoring/sidekiq'
    end
  end

  namespace :installation do
    get 'onboarding', to: 'onboarding#index'
    post 'onboarding', to: 'onboarding#create'
  end

  # ---------------------------------------------------------------------
  # Routes for swagger docs
  get '/swagger/*path', to: 'swagger#respond'
  get '/swagger', to: 'swagger#respond'

  # ----------------------------------------------------------------------
  # Routes for testing
  resources :widget_tests, only: [:index] unless Rails.env.production?
end
