# Receives the events of an unofficial WhatsApp session from Evolution Go. The token query
# parameter identifies the inbox; as a query parameter it is filtered out of the request
# logs. Bodies carry customer messages, so only the event name is logged.
class Webhooks::EvolutionGoController < ActionController::API
  def process_payload
    connection = EvolutionGoConnection.find_by(webhook_token: params[:token].to_s)
    return head :not_found if connection.nil?

    payload = request.request_parameters.except('token', 'evolution_go')
    Rails.logger.info("[EvolutionGo webhook] inbox=#{connection.inbox_id} event=#{payload['event']}")
    EvolutionGo::WebhookEventJob.perform_later(connection.id, payload)
    head :ok
  end
end
