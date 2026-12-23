class Voip::WebhookEventJob < ApplicationJob
  queue_as :default
  # The arguments carry customer data (name, number, message text): kept out of the logs
  self.log_arguments = false

  def perform(account, payload)
    payload = payload.with_indifferent_access
    Voip::RecordingService.new(account: account, payload: payload).perform if payload[:event] == 'call.recording'
  end
end
