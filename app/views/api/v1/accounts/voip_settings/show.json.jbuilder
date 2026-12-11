json.configured @voip_setting.persisted?
json.provider_name @voip_setting.provider_name
json.websocket_url @voip_setting.websocket_url
json.sip_domain @voip_setting.sip_domain
json.dial_strip_prefix @voip_setting.dial_strip_prefix
json.whatsapp_route_enabled @voip_setting.whatsapp_route_enabled
json.whatsapp_route_prefix @voip_setting.whatsapp_route_prefix
json.webhook_url(@voip_setting.persisted? ? "#{ENV.fetch('FRONTEND_URL', '')}/webhooks/voip?token=#{@voip_setting.webhook_token}" : nil)
