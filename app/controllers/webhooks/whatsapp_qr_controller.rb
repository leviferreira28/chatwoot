# Receives the events of an unofficial WhatsApp session from its engine. The token query
# parameter identifies the inbox; as a query parameter it is filtered out of the request
# logs. Bodies carry customer messages, so only the event name is logged.
class Webhooks::WhatsappQrController < ActionController::API
  def process_payload
    connection = WhatsappQrConnection.find_by(webhook_token: params[:token].to_s)
    return head :not_found if connection.nil?

    payload = request.request_parameters.except('token', 'whatsapp_qr', 'apikey')
    Rails.logger.info("[WhatsApp QR webhook] inbox=#{connection.inbox_id} event=#{payload['event']}")
    WhatsappQr::WebhookEventJob.perform_later(connection.id, payload)
    head :ok
  end
end
