class EvolutionGo::WebhookEventJob < ApplicationJob
  queue_as :high

  CONNECTED_EVENTS = %w[Connected PairSuccess].freeze
  DISCONNECTED_EVENTS = %w[LoggedOut Disconnected ConnectFailure TemporaryBan].freeze

  def perform(connection_id, payload)
    connection = EvolutionGoConnection.find_by(id: connection_id)
    return if connection.nil?

    event = payload['event']
    if event == 'Message'
      receive_message(connection, payload['data'] || {})
    elsif CONNECTED_EVENTS.include?(event)
      connection.update!(status: :connected, connected_at: connection.connected_at || Time.current,
                         phone_number: EvolutionGo::Jid.phone(payload.dig('data', 'ID')) || connection.phone_number)
    elsif DISCONNECTED_EVENTS.include?(event)
      connection.update!(status: :disconnected, connected_at: nil)
    end
  end

  private

  # As the transport of an official inbox (hybrid mode) the session receives the same
  # messages the official number does; the official inbox keeps them, so here they are dropped
  def receive_message(connection, data)
    return if connection.hybrid_transport?

    EvolutionGo::IncomingMessageService.new(inbox: connection.inbox, data: data).perform
  end
end
