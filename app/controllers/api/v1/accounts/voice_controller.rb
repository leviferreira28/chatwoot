# Speech for a short text in the ElevenLabs voice the Super Admin chose. 404 when no voice is
# set up, so the dashboard keeps the browser's own voice.
class Api::V1::Accounts::VoiceController < Api::V1::Accounts::BaseController
  def create
    return head :not_found unless KzVoice::ElevenLabsService.configured?

    audio = KzVoice::ElevenLabsService.new(params.require(:text).to_s.strip).perform
    send_data audio, type: 'audio/mpeg', disposition: 'inline'
  rescue KzVoice::ElevenLabsService::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end
end
