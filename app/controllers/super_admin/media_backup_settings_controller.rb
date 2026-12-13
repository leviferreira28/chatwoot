# The installation's media backup bucket (S3 compatible), under Settings of the Super Admin
# panel: for every account or only the chosen ones.
class SuperAdmin::MediaBackupSettingsController < SuperAdmin::ApplicationController
  TEST_OBJECT = '.chatwoot-backup-test'.freeze

  before_action :fetch_setting

  def show; end

  def update
    attributes = setting_params
    # The form never shows the saved secret, so a blank one keeps it
    attributes = attributes.except(:secret_access_key) if attributes[:secret_access_key].blank? && @setting.persisted?
    attributes[:account_ids] = Array(attributes[:account_ids]).compact_blank.map(&:to_i)

    if @setting.update(attributes)
      redirect_to super_admin_media_backup_setting_path, notice: I18n.t('super_admin.media_backup.saved')
    else
      flash.now[:alert] = @setting.errors.full_messages.to_sentence
      render :show, status: :unprocessable_entity
    end
  end

  # Writes and removes a small object to prove the bucket accepts uploads
  def test
    return redirect_to super_admin_media_backup_setting_path, alert: I18n.t('media_backup.test.not_configured') unless @setting.persisted?

    client = @setting.s3_client
    key = @setting.prefixed(TEST_OBJECT)
    client.put_object(bucket: @setting.bucket, key: key, body: 'ok')
    client.delete_object(bucket: @setting.bucket, key: key)
    redirect_to super_admin_media_backup_setting_path, notice: I18n.t('media_backup.test.success', bucket: @setting.bucket)
  rescue Aws::Errors::ServiceError, Seahorse::Client::NetworkingError, ArgumentError => e
    redirect_to super_admin_media_backup_setting_path, alert: I18n.t('media_backup.test.failed', error: e.message.truncate(200))
  end

  def run
    unless @setting.persisted? && @setting.enabled?
      return redirect_to super_admin_media_backup_setting_path, alert: I18n.t('media_backup.test.not_configured')
    end

    MediaBackup::RunJob.perform_later
    redirect_to super_admin_media_backup_setting_path, notice: I18n.t('media_backup.run.queued')
  end

  private

  def fetch_setting
    @setting = MediaBackupSetting.first || MediaBackupSetting.new
  end

  def setting_params
    params.require(:media_backup_setting).permit(:enabled, :endpoint, :region, :bucket, :prefix, :force_path_style,
                                                 :access_key_id, :secret_access_key, :all_accounts, account_ids: [])
  end
end
