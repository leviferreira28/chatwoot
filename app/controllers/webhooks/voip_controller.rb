# Receives call events from an account's PBX. The token query parameter identifies the
# account (Settings > Integration > Phone); as a query parameter it is filtered out of
# the request logs, which a path segment would not be. Bodies carry customer numbers,
# recording links and transcriptions, so only the event name is logged.
class Webhooks::VoipController < ActionController::API
  def process_payload
    voip_setting = AccountVoipSetting.find_by(webhook_token: params[:token].to_s)
    return head :not_found if voip_setting.nil?

    payload = request.request_parameters.except('token', 'voip')
    Rails.logger.info("[VoIP webhook] account=#{voip_setting.account_id} event=#{payload['event']}")
    Voip::WebhookEventJob.perform_later(voip_setting.account, payload)
    head :ok
  end
end
