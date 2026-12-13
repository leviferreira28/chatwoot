# Records creations, changes and deletions of a settings screen's records in the audit
# (AuditEntry), with each changed field before and after. Secrets show only that they
# changed. A save that changes nothing audited records nothing.
#
#   kz_audited screen: 'team', label: :name
#   kz_audited screen: 'team_member', label: ->(member) { member.user&.name }, account: ->(member) { member.team&.account_id }
module KzAuditable
  extend ActiveSupport::Concern

  IGNORED_FIELDS = %w[id created_at updated_at account_id].freeze
  SECRET_FIELD = /password|token|secret|api_key|_key\z|credential|private_key|client_secret/i
  MASK = '••••••'.freeze

  included do
    class_attribute :kz_audit_options, instance_writer: false
  end

  class_methods do
    # fields: { only: [...] } or { except: [...] }
    def kz_audited(screen:, label: nil, account: :account_id, fields: {}, on: %i[create update destroy])
      self.kz_audit_options = {
        screen: screen, label: label, account: account,
        only: fields[:only]&.map(&:to_s), except: Array(fields[:except]).map(&:to_s)
      }
      after_create_commit { kz_audit('create') } if on.include?(:create)
      after_update_commit { kz_audit('update') } if on.include?(:update)
      after_destroy_commit { kz_audit('destroy') } if on.include?(:destroy)
    end
  end

  private

  def kz_audit(action)
    details = kz_audit_details(action)
    return if action == 'update' && details.empty?

    account_id = kz_audit_value(kz_audit_options[:account])
    return if account_id.blank?

    AuditEntry.record!(action: action, screen: kz_audit_options[:screen], details: details,
                       target: { record: self, label: kz_audit_label, account_id: account_id })
  end

  def kz_audit_details(action)
    pairs = kz_audit_pairs(action).select { |field, _| kz_audited_field?(field) }
    pairs = pairs.reject { |_, (before, after)| before.blank? && after.blank? } unless action == 'update'
    pairs.each_with_object({}) { |(field, (before, after)), details| details.merge!(kz_field_details(field, before, after)) }
  end

  # { field => [before, after] }
  def kz_audit_pairs(action)
    case action
    when 'create' then attributes.transform_values { |value| [nil, value] }
    when 'destroy' then attributes.transform_values { |value| [value, nil] }
    else saved_changes
    end
  end

  def kz_audited_field?(field)
    return false if IGNORED_FIELDS.include?(field) || kz_audit_options[:except].include?(field)

    kz_audit_options[:only].nil? || kz_audit_options[:only].include?(field)
  end

  # Settings hashes list each key that changed ("settings.greeting_message")
  def kz_field_details(field, before, after)
    return { field => kz_mask(field, before, after) } unless before.is_a?(Hash) || after.is_a?(Hash)

    before = before.to_h
    after = after.to_h
    (before.keys | after.keys).each_with_object({}) do |key, details|
      next if before[key] == after[key]

      details["#{field}.#{key}"] = kz_mask(key.to_s, before[key], after[key])
    end
  end

  def kz_mask(field, before, after)
    return [before, after] unless field.match?(SECRET_FIELD)

    [before.present? ? MASK : nil, after.present? ? MASK : nil]
  end

  def kz_audit_label
    kz_audit_value(kz_audit_options[:label]) || "##{id}"
  end

  def kz_audit_value(option)
    case option
    when Proc then option.call(self)
    when Symbol then public_send(option)
    end
  end
end
