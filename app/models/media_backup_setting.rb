# == Schema Information
#
# Table name: media_backup_settings
#
#  id                :bigint           not null, primary key
#  access_key_id     :string           not null
#  account_ids       :bigint           default([]), not null, is an Array
#  all_accounts      :boolean          default(TRUE), not null
#  backed_up_count   :integer          default(0), not null
#  bucket            :string           not null
#  enabled           :boolean          default(TRUE), not null
#  endpoint          :string
#  force_path_style  :boolean          default(FALSE), not null
#  last_blob_id      :bigint           default(0), not null
#  last_error        :text
#  last_run_at       :datetime
#  prefix            :string
#  region            :string           not null
#  secret_access_key :text             not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#

# S3-compatible bucket that receives a copy of every uploaded file (attachments, audio,
# images). Set by a super admin in the Super Admin panel, for every account or only the
# chosen ones; MediaBackup::RunJob copies new files every hour, keeping the local storage
# folder layout so a restore is a plain copy back. Changing which accounts are backed up
# starts over from the first file, so the accounts added get their older files too.
class MediaBackupSetting < ApplicationRecord
  encrypts :secret_access_key

  validates :region, :bucket, :access_key_id, :secret_access_key, presence: true
  validates :bucket, format: { with: /\A[a-z0-9][a-z0-9.\-]{1,61}[a-z0-9]\z/ }
  validates :prefix, format: { with: %r{\A[\w\-./]*\z} }, length: { maximum: 100 }
  validate :endpoint_uses_https
  validate :single_setting, on: :create
  validate :accounts_chosen

  before_save :restart_on_scope_change

  def self.active
    find_by(enabled: true)
  end

  def s3_client
    require 'aws-sdk-s3'
    options = { region: region, access_key_id: access_key_id, secret_access_key: secret_access_key, force_path_style: force_path_style }
    options[:endpoint] = endpoint if endpoint.present?
    Aws::S3::Client.new(options)
  end

  # Same relative path as ActiveStorage's disk service uses under storage/
  def object_key(blob_key)
    prefixed("#{blob_key[0..1]}/#{blob_key[2..3]}/#{blob_key}")
  end

  def prefixed(path)
    prefix.present? ? "#{prefix.delete_suffix('/')}/#{path}" : path
  end

  private

  def endpoint_uses_https
    return if endpoint.blank? || endpoint.start_with?('https://')

    errors.add(:endpoint, I18n.t('media_backup.errors.endpoint'))
  end

  def accounts_chosen
    return if all_accounts? || account_ids.compact_blank.any?

    errors.add(:account_ids, I18n.t('media_backup.errors.no_accounts'))
  end

  def restart_on_scope_change
    self.last_blob_id = 0 if persisted? && (all_accounts_changed? || account_ids_changed?)
  end

  def single_setting
    errors.add(:base, I18n.t('media_backup.errors.already_exists')) if MediaBackupSetting.exists?
  end
end
