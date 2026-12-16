# "Testar voz" on the global ElevenLabs credential (Super Admin › Credenciais): asks ElevenLabs for a short phrase
# with the saved key and voice, skipping the cache, and plays it in a new tab. When it fails,
# the settings page shows ElevenLabs' own reason (wrong key, voice not found, plan, credits).
class SuperAdmin::VoiceTestsController < SuperAdmin::ApplicationController
  def create
    audio = KzVoice::ElevenLabsService.new(I18n.t('kz_voice.test_phrase')).test
    render html: test_page(audio)
  rescue KzVoice::ElevenLabsService::Error => e
    credential = KzVoice::ElevenLabsService.credential
    redirect_to credential ? super_admin_credential_path(credential) : super_admin_credentials_path, flash: { alert: e.message }
  end

  private

  # The audio goes inside the page: the browser's own player would fetch the address again
  # with GET, which this POST-only test doesn't answer, and show an empty player
  def test_page(audio)
    player = helpers.tag.audio(controls: true, autoplay: true, src: "data:audio/mpeg;base64,#{Base64.strict_encode64(audio)}")
    helpers.tag.div do
      helpers.safe_join([helpers.tag.p(I18n.t('kz_voice.test_ok')), player])
    end
  end
end
