# Receives VMix VoIP PBX webhooks (configured in VMix under Ajustes Gerais → Webhooks).
# VMix doesn't document the request body, so for now the payload is only written to the
# log; once real samples are captured, the "recording available" event will fill
# CallLog#recording_url.
class Webhooks::VmixController < ActionController::API
  MAX_LOGGED_PAYLOAD = 4000

  def process_payload
    return head :not_found unless token_valid?

    Rails.logger.info("[VMix webhook] #{request.content_type} #{request.raw_post.first(MAX_LOGGED_PAYLOAD)}")
    head :ok
  end

  private

  def token_valid?
    expected_token = ENV.fetch('VOIP_WEBHOOK_TOKEN', '')
    expected_token.present? && ActiveSupport::SecurityUtils.secure_compare(params[:token].to_s, expected_token)
  end
end
