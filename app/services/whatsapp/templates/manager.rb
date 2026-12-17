# Creates and deletes message templates in the channel's WhatsApp Business Account and reads
# their status, for Settings › Modelos. After a change the channel's template list is synced,
# so the new template shows (as pending) and a deleted one goes away.
class Whatsapp::Templates::Manager
  pattr_initialize [:channel!]

  def self.meta_error(response)
    body = response.parsed_response
    error = body.is_a?(Hash) ? body['error'] : nil
    return response.message.to_s if error.blank?

    [error['error_user_title'], error['error_user_msg'].presence || error['message']].compact_blank.join(': ').truncate(400)
  end

  # Returns Meta's answer: id, status and category
  def create(body)
    response = HTTParty.post("#{business_account_url}/message_templates",
                             headers: headers, body: body.to_json, timeout: 60)
    raise_meta_error(response) unless response.success?

    sync
    response.parsed_response
  end

  def delete(name)
    response = HTTParty.delete("#{business_account_url}/message_templates", headers: headers, query: { name: name }, timeout: 60)
    raise_meta_error(response) unless response.success?

    sync
  end

  # Status and rejection reason of a template, by name and language
  def status(name, language)
    query = { name: name, fields: 'name,language,status,rejected_reason,category' }
    response = HTTParty.get("#{business_account_url}/message_templates", headers: headers, query: query, timeout: 60)
    return nil unless response.success?

    Array(response['data']).find { |template| template['name'] == name && template['language'] == language }
  end

  def sync
    channel.sync_templates
  rescue StandardError => e # the template list refreshes later on its own
    Rails.logger.warn("[TEMPLATES] sync after change failed for channel #{channel.id}: #{e.message}")
  end

  private

  def raise_meta_error(response)
    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.meta', error: self.class.meta_error(response))
  end

  def headers
    { 'Authorization' => "Bearer #{channel.template_access_token}", 'Content-Type' => 'application/json' }
  end

  def business_account_url
    "#{ENV.fetch('WHATSAPP_CLOUD_BASE_URL', 'https://graph.facebook.com')}/#{GlobalConfigService.load('WHATSAPP_API_VERSION', 'v22.0')}/" \
      "#{channel.provider_config['business_account_id']}"
  end
end
