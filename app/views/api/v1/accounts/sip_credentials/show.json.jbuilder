json.configured @sip_credential.present?
json.websocket_url ENV.fetch('VOIP_WEBSOCKET_URL', nil)
json.sip_domain ENV.fetch('VOIP_SIP_DOMAIN', nil)
json.dial_strip_prefix ENV.fetch('VOIP_DIAL_STRIP_PREFIX', '55')
json.sip_username @sip_credential&.sip_username
json.sip_password @sip_credential&.sip_password
