# "Testar voz" on Super Admin › Settings › Voz (ElevenLabs): asks ElevenLabs for a short phrase
# with the saved key and voice, skipping the cache, and plays it in a new tab. When it fails,
# the settings page shows ElevenLabs' own reason (wrong key, voice not found, plan, credits).
class SuperAdmin::VoiceTestsController < SuperAdmin::ApplicationController
  def create
    audio = KzVoice::ElevenLabsService.new(I18n.t('kz_voice.test_phrase')).test
    send_data audio, type: 'audio/mpeg', disposition: 'inline'
  rescue KzVoice::ElevenLabsService::Error => e
    redirect_to super_admin_app_config_path(config: 'elevenlabs'), flash: { alert: e.message }
  end
end
