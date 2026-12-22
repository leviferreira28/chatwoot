module AccountSettingsSchema
  extend ActiveSupport::Concern

  CAPTAIN_MODEL_PROPERTIES = Llm::Models.model_feature_keys.index_with { { 'type': %w[string null] } }.freeze
  CAPTAIN_FEATURE_PROPERTIES = Llm::Models.feature_keys.index_with { { 'type': %w[boolean null] } }.freeze

  SETTINGS_PARAMS_SCHEMA = {
    'type': 'object',
    'properties':
      {
        'auto_resolve_after': { 'type': %w[integer null], 'maximum': 1_439_856 },
        'auto_resolve_message': { 'type': %w[string null] },
        'auto_resolve_ignore_waiting': { 'type': %w[boolean null] },
        'audio_transcriptions': { 'type': %w[boolean null] },
        'auto_translate': { 'type': %w[boolean null] },
        'translation_provider': { 'type': %w[string null], 'enum': ['captain', 'google_translate', nil] },
        'auto_resolve_label': { 'type': %w[string null] },
        'enforce_mfa': { 'type': %w[boolean null] },
        'keep_pending_on_bot_failure': { 'type': %w[boolean null] },
        'copilot_classic_layout': { 'type': %w[boolean null] },
        'closed_conversations_limit': { 'type': %w[integer null], 'minimum': 10, 'maximum': 500 },
        'agents_hand_to_bot': { 'type': %w[boolean null] },
        'loyalty_days': { 'type': %w[integer null], 'minimum': 1, 'maximum': 365 },
        'agents_mark_loyalty': { 'type': %w[boolean null] },
        'daily_message_enabled': { 'type': %w[boolean null] },
        'colleague_invite_minutes': { 'type': %w[integer null], 'minimum': 1, 'maximum': 240 },
        'auto_national_holidays': { 'type': %w[boolean null] },
        'whatsapp_strip_ninth_digit': { 'type': %w[boolean null] },
        'greeting_message': { 'type': %w[string null], 'maxLength': 1000 },
        'greeting_on_take': { 'type': %w[boolean null] },
        'hubsoft_ticket_required': { 'type': %w[boolean null] },
        'closing_message': { 'type': %w[string null], 'maxLength': 1000 },
        'agent_close_modes': {
          'type': %w[array null], 'minItems': 1, 'uniqueItems': true,
          'items': { 'type': 'string', 'enum': %w[default direct farewell] }
        },
        'store_locations': {
          'type': %w[array null],
          'maxItems': 20,
          'items': {
            'type': 'object',
            'required': %w[name latitude longitude],
            'properties': {
              'name': { 'type': 'string', 'minLength': 1 },
              'address': { 'type': %w[string null] },
              'latitude': { 'type': 'number', 'minimum': -90, 'maximum': 90 },
              'longitude': { 'type': 'number', 'minimum': -180, 'maximum': 180 }
            }
          }
        },
        'national_holidays_years': { 'type': %w[array null], 'items': { 'type': 'integer' } },
        'captain_auto_resolve_mode': { 'type': %w[string null], 'enum': ['evaluated', 'legacy', 'disabled', nil] },
        'conversation_required_attributes': {
          'type': %w[array null],
          'items': { 'type': 'string' }
        },
        'captain_models': {
          'type': %w[object null],
          'properties': CAPTAIN_MODEL_PROPERTIES,
          'additionalProperties': false
        },
        'captain_features': {
          'type': %w[object null],
          'properties': CAPTAIN_FEATURE_PROPERTIES,
          'additionalProperties': false
        },
        'copilot': {
          'type': %w[object null],
          'properties': {
            'show_on_home': { 'type': %w[boolean null] },
            'assistant_id': { 'type': %w[integer null] }
          },
          'additionalProperties': false
        }
      },
    'required': [],
    'additionalProperties': true
  }.to_json.freeze
end
