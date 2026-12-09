json.payload do
  json.array! @call_logs do |call_log|
    json.id call_log.id
    json.user_id call_log.user_id
    json.user_name call_log.user.available_name
    json.phone call_log.phone
    json.contact_id call_log.contact_id
    json.contact_name call_log.contact&.name
    json.conversation_id call_log.conversation&.display_id
    json.direction call_log.direction
    json.status call_log.status
    json.duration_seconds call_log.duration_seconds
    json.started_at call_log.started_at.to_i
    json.recording_url call_log.recording_url
    json.transcription call_log.transcription
  end
end
