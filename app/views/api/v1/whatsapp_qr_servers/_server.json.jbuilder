json.provider server.provider
json.configured server.persisted?
json.base_url server.base_url
json.api_key_saved server.api_key.present?
# Without a saved server, the stack's variables (if any) are in use
json.environment_url server.persisted? ? nil : WhatsappQrServer.environment_url(server.provider)
