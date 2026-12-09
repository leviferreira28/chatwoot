# The installation's media backup bucket, managed from the dashboard by super admins only.
class Api::V1::MediaBackupSettingsController < Api::BaseController
  TEST_OBJECT = '.chatwoot-backup-test'.freeze

  before_action :ensure_super_admin
  before_action :fetch_setting

  def show; end

  def update
    attributes = setting_params
    # The form never shows the saved secret, so a blank one keeps it
    attributes = attributes.except(:secret_access_key) if attributes[:secret_access_key].blank? && @setting.persisted?
    @setting.update!(attributes)
    render :show
  end

  # Writes and removes a small object to prove the bucket accepts uploads
  def test
    return render_could_not_create_error(I18n.t('media_backup.test.not_configured')) unless @setting.persisted?

    client = @setting.s3_client
    key = @setting.prefixed(TEST_OBJECT)
    client.put_object(bucket: @setting.bucket, key: key, body: 'ok')
    client.delete_object(bucket: @setting.bucket, key: key)
    render json: { message: I18n.t('media_backup.test.success', bucket: @setting.bucket) }
  rescue Aws::Errors::ServiceError, Seahorse::Client::NetworkingError, ArgumentError => e
    render_could_not_create_error(I18n.t('media_backup.test.failed', error: e.message.truncate(200)))
  end

  def run
    return render_could_not_create_error(I18n.t('media_backup.test.not_configured')) unless @setting.persisted? && @setting.enabled?

    MediaBackup::RunJob.perform_later
    render json: { message: I18n.t('media_backup.run.queued') }
  end

  private

  def ensure_super_admin
    head :unauthorized unless Current.user.is_a?(SuperAdmin)
  end

  def fetch_setting
    @setting = MediaBackupSetting.first || MediaBackupSetting.new
  end

  def setting_params
    params.require(:media_backup_setting)
          .permit(:enabled, :endpoint, :region, :bucket, :prefix, :force_path_style, :access_key_id, :secret_access_key)
  end
end
