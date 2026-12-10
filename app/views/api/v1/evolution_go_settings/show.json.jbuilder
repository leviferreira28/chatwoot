json.configured @setting.persisted?
json.base_url @setting.base_url
json.api_key_saved @setting.api_key.present?
# Without a saved server, the stack's variables (if any) are in use
json.using_environment !@setting.persisted? && ENV['EVOLUTION_GO_URL'].present? && ENV['EVOLUTION_GO_API_KEY'].present?
json.environment_url ENV.fetch('EVOLUTION_GO_URL', nil)
