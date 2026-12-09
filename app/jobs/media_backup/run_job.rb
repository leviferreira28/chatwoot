class MediaBackup::RunJob < ApplicationJob
  queue_as :scheduled_jobs

  LOCK_KEY = 'MEDIA_BACKUP_RUNNING'.freeze
  LOCK_TTL = 55.minutes

  def perform
    setting = MediaBackupSetting.active
    return if setting.nil?
    # A run can outlast the hour with a large first backup; never run two at once
    return unless Redis::Alfred.set(LOCK_KEY, 1, nx: true, ex: LOCK_TTL.to_i)

    begin
      MediaBackup::RunService.new(setting: setting).perform
    ensure
      Redis::Alfred.delete(LOCK_KEY)
    end
  end
end
