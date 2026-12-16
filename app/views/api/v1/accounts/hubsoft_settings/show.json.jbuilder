json.configured @setting.persisted?
json.enabled @setting.enabled
json.base_url @setting.base_url
json.client_id @setting.client_id
json.username @setting.username
json.pix_key @setting.pix_key
json.pix_key_type @setting.pix_key_type
json.secrets_saved @setting.client_secret.present? && @setting.password.present?
json.max_promise_days @setting.promise_days_limit
json.show_pppoe_password @setting.pppoe_password_visible?
