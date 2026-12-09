class Voip::WebhookEventJob < ApplicationJob
  queue_as :default

  def perform(account, payload)
    payload = payload.with_indifferent_access
    Voip::RecordingService.new(account: account, payload: payload).perform if payload[:event] == 'call.recording'
  end
end
