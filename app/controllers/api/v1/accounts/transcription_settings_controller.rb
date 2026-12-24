# Audio transcription (GroqCloud, OpenAI, ElevenLabs or a compatible server), managed by the account administrator. The key is
# never sent back; a blank key in the form keeps the saved one.
class Api::V1::Accounts::TranscriptionSettingsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_setting

  def show
    render json: present_setting
  end

  def update
    @setting.assign_attributes(setting_params.except(:api_key))
    @setting.api_key = setting_params[:api_key].strip if setting_params[:api_key].present?
    @setting.save!
    render json: present_setting
  end

  # Erases the service and its key; transcriptions already made stay under their audios
  def destroy
    @setting.destroy! if @setting.persisted?
    head :ok
  end

  private

  def fetch_setting
    @setting = Current.account.transcription_setting || Current.account.build_transcription_setting
  end

  def setting_params
    params.require(:transcription_setting).permit(:enabled, :transcribe_incoming, :transcribe_outgoing, :api_key, :language, :model,
                                                  :provider, :base_url)
  end

  def present_setting
    {
      configured: @setting.persisted? && @setting.enabled? && @setting.api_key.present?,
      enabled: @setting.enabled?,
      transcribe_incoming: @setting.transcribe_incoming?,
      transcribe_outgoing: @setting.transcribe_outgoing?,
      has_api_key: @setting.api_key.present?,
      language: @setting.language,
      model: @setting.model,
      provider: @setting.provider,
      base_url: @setting.base_url,
      models: AccountTranscriptionSetting::MODELS
    }
  end
end
