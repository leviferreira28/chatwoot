# Copies the files uploaded since the last run to the backup bucket, oldest first. Blobs
# never change after upload, so the id of the last copied blob is the whole progress
# state; it is saved after each file, so an interrupted run resumes where it stopped.
class MediaBackup::RunService
  BATCH_LIMIT = 2000
  # Records that hold an account's files; users' avatars belong to no account
  ACCOUNT_RECORDS = [Attachment, Contact, Inbox, CannedResponse, Macro, AutomationRule, AccountAppearance, Portal].freeze

  pattr_initialize [:setting!]

  def perform
    client = setting.s3_client
    copied = 0
    blobs.order(:id).limit(BATCH_LIMIT).each do |blob|
      copied += 1 if copy(client, blob)
      setting.update_columns(last_blob_id: blob.id) # rubocop:disable Rails/SkipsModelValidations
    end
    setting.update!(last_run_at: Time.current, last_error: nil, backed_up_count: setting.backed_up_count + copied)
  rescue Aws::Errors::ServiceError, Seahorse::Client::NetworkingError, ActiveRecord::Encryption::Errors::Decryption => e
    setting.update!(last_run_at: Time.current, last_error: e.message.truncate(500))
  end

  # Files of the chosen accounts not copied yet
  def pending_count
    blobs.count
  end

  private

  def blobs
    pending = ActiveStorage::Blob.where(ActiveStorage::Blob.arel_table[:id].gt(setting.last_blob_id))
    return pending if setting.all_accounts?

    pending.where(id: ActiveStorage::Attachment.where(account_files_condition).select(:blob_id))
  end

  # Files attached to the chosen accounts or to their records
  def account_files_condition
    attachments = ActiveStorage::Attachment.arel_table
    ids = setting.account_ids
    conditions = ACCOUNT_RECORDS.map do |klass|
      attachments[:record_type].eq(klass.name).and(attachments[:record_id].in(klass.where(account_id: ids).select(:id).arel))
    end
    conditions << attachments[:record_type].eq('Account').and(attachments[:record_id].in(ids))
    conditions.reduce(:or)
  end

  def copy(client, blob)
    blob.open do |file|
      client.put_object(bucket: setting.bucket, key: setting.object_key(blob.key), body: file,
                        content_type: blob.content_type, metadata: { 'filename' => ascii_filename(blob) })
    end
    true
  rescue ActiveStorage::FileNotFoundError
    # Purged before it could be copied; nothing left to back up
    false
  end

  # S3 metadata only carries ASCII
  def ascii_filename(blob)
    blob.filename.to_s.unicode_normalize(:nfkd).encode('ASCII', invalid: :replace, undef: :replace, replace: '')
  end
end
