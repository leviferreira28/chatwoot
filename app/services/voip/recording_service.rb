# Attaches a PBX recording (link and transcription) to the softphone call it belongs to.
# The PBX doesn't know the browser's call, so the call is found by the agent's
# extension, the other party's number and the time the recording finished. VMix sends
# the event once per call leg, so a call already holding this provider call id is skipped.
class Voip::RecordingService
  # How long before the recording ended the call may have started, beyond its length
  MATCH_WINDOW = 10.minutes

  pattr_initialize [:account!, :payload!]

  def perform
    return if agent.nil? || recording_url.blank? || other_party_number.blank?
    return if account.call_logs.exists?(provider_call_id: provider_call_id)

    call_log = matching_call_log
    return if call_log.nil?

    call_log.update!(recording_url: recording_url, transcription: transcription, provider_call_id: provider_call_id)
    add_private_note(call_log) if call_log.conversation && transcription.present?
    call_log
  end

  private

  def agent
    @agent ||= AgentSipCredential.find_by(account: account, sip_username: payload[:sip_id].to_s)&.user
  end

  def recording_url
    url = payload[:recording_url].to_s
    url if url.start_with?('https://')
  end

  def transcription
    payload[:transcription].presence
  end

  def provider_call_id
    payload[:call_id].to_s
  end

  def other_party_number
    party = payload[:direction] == 'outbound' ? payload[:to] : payload[:from]
    party.is_a?(Hash) ? party[:number].to_s.gsub(/\D/, '') : ''
  end

  def matching_call_log
    finished_at = Time.zone.parse(payload[:timestamp].to_s) || Time.current
    earliest_start = finished_at - payload[:duration_seconds].to_i.seconds - MATCH_WINDOW
    account.call_logs
           .where(user: agent, recording_url: nil, started_at: earliest_start..finished_at)
           .where(CallLog.arel_table[:phone].matches("%#{other_party_number.last(CallLogs::CreateService::PHONE_MATCH_DIGITS)}"))
           .order(started_at: :desc)
           .first
  end

  def add_private_note(call_log)
    call_log.conversation.messages.create!(
      account: account,
      inbox: call_log.conversation.inbox,
      message_type: :activity,
      private: true,
      content: I18n.t('call_logs.recording_note', agent: agent.available_name, phone: call_log.phone, transcription: transcription)
    )
  end
end
