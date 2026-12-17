# Uploads the example file of a media header (image, video or PDF) with Meta's Resumable
# Upload API and returns its handle, which the template creation needs. Uses the Meta app the
# channel was connected with (MetaApp) or the installation's own WHATSAPP_APP_ID.
class Whatsapp::Templates::MediaUploader
  include Whatsapp::MetaAppCredentials

  ALLOWED_TYPES = { 'IMAGE' => %w[image/jpeg image/png], 'VIDEO' => %w[video/mp4], 'DOCUMENT' => %w[application/pdf] }.freeze
  MAX_SIZE = { 'IMAGE' => 5.megabytes, 'VIDEO' => 16.megabytes, 'DOCUMENT' => 20.megabytes }.freeze
  TIMEOUT_SECONDS = 120

  pattr_initialize [:channel!, :file!, :format!]

  def perform
    validate!
    session = start_session
    upload(session)
  end

  private

  def validate!
    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.media_type') unless allowed_type?
    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.media_size') if file.size > MAX_SIZE[format]
    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.no_app_id') if meta_app_id.blank?
  end

  def allowed_type?
    ALLOWED_TYPES.fetch(format, []).include?(file.content_type)
  end

  def meta_app_id
    @meta_app = MetaApp.for_channel(channel)
    app_id
  end

  def start_session
    response = HTTParty.post("#{graph_url}/#{meta_app_id}/uploads",
                             query: { file_name: file.original_filename, file_length: file.size, file_type: file.content_type,
                                      access_token: channel.template_access_token },
                             timeout: TIMEOUT_SECONDS)
    check!(response)['id']
  end

  def upload(session)
    response = HTTParty.post("#{graph_url}/#{session}",
                             headers: { 'Authorization' => "OAuth #{channel.template_access_token}", 'file_offset' => '0' },
                             body: File.binread(file.path), timeout: TIMEOUT_SECONDS)
    check!(response)['h']
  end

  def check!(response)
    return response.parsed_response if response.success? && response.parsed_response.is_a?(Hash)

    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.meta', error: Whatsapp::Templates::Manager.meta_error(response))
  end

  def graph_url
    "#{ENV.fetch('WHATSAPP_CLOUD_BASE_URL', 'https://graph.facebook.com')}/#{GlobalConfigService.load('WHATSAPP_API_VERSION', 'v22.0')}"
  end
end
