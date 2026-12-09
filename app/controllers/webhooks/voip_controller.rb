# Receives call events from an account's PBX. The token query parameter identifies the
# account (Settings > Integration > Phone); as a query parameter it is filtered out of
# the request logs, which a path segment would not be. PBXs don't share a body format, so for now
# the payload is only logged; once real samples are captured, the "recording available"
# event will fill CallLog#recording_url.
class Webhooks::VoipController < ActionController::API
  MAX_LOGGED_PAYLOAD = 4000

  def process_payload
    voip_setting = AccountVoipSetting.find_by(webhook_token: params[:token].to_s)
    return head :not_found if voip_setting.nil?

    Rails.logger.info(
      "[VoIP webhook] account=#{voip_setting.account_id} #{request.content_type} #{request.raw_post.first(MAX_LOGGED_PAYLOAD)}"
    )
    head :ok
  end
end
