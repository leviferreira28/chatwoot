# The account's own PBX wins; the VOIP_* variables are the installation default. A PBX the
# account turned off gives the softphone nothing to register to.
voip_setting = Current.account.voip_setting
phone_off = voip_setting && !voip_setting.enabled?
json.configured @sip_credential.present?
json.phone_off phone_off
json.websocket_url phone_off ? nil : (voip_setting&.websocket_url || ENV.fetch('VOIP_WEBSOCKET_URL', nil))
json.sip_domain phone_off ? nil : (voip_setting&.sip_domain || ENV.fetch('VOIP_SIP_DOMAIN', nil))
json.dial_strip_prefix voip_setting ? voip_setting.dial_strip_prefix : ENV.fetch('VOIP_DIAL_STRIP_PREFIX', '55')
# Route to the customers' WhatsApp, when the account's PBX has one
json.whatsapp_route_enabled voip_setting&.whatsapp_route_enabled || false
json.sip_username @sip_credential&.sip_username
json.sip_password @sip_credential&.sip_password
json.extension @sip_credential&.extension
