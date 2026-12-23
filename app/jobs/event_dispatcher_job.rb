class EventDispatcherJob < ApplicationJob
  queue_as :critical
  # The event's data has the changed fields with old and new values (a contact's name or number,
  # a message's text): kept out of the logs
  self.log_arguments = false

  def perform(event_name, timestamp, data)
    Rails.configuration.dispatcher.async_dispatcher.publish_event(event_name, timestamp, data)
  end
end
