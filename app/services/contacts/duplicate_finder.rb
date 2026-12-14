# Contacts of an account that are probably the same person: Brazilian mobiles saved with and
# without the ninth digit (+55 75 9 9999-0000 and +55 75 9999-0000) and the same e-mail.
# Returns up to MAX_GROUPS groups of contacts, the ninth digit ones first.
class Contacts::DuplicateFinder
  MAX_GROUPS = 100
  BATCH_SIZE = 5000
  # +55, area code, 9, eight digits / +55, area code, eight digits of a mobile (6 to 9)
  WITH_NINTH = /\A\+55(\d{2})9(\d{8})\z/
  WITHOUT_NINTH = /\A\+55(\d{2})([6-9]\d{7})\z/
  # Saved without the country code: +75 9 9251-1474 / +75 9251-1474
  MISSING_COUNTRY = /\A\+([1-9]{2})9?([6-9]\d{7})\z/

  pattr_initialize [:account!]

  # The same number with and without the ninth digit: '+557599990000' for both forms
  def self.mobile_key(phone_number)
    number = phone_number.to_s
    match = WITH_NINTH.match(number) || WITHOUT_NINTH.match(number) || MISSING_COUNTRY.match(number)
    match && "+55#{match[1]}#{match[2]}"
  end

  # The form WhatsApp uses: with the ninth digit up to area code 30, without it from 31 on
  def self.whatsapp_form?(phone_number)
    match = WITH_NINTH.match(phone_number.to_s)
    area_code = (match || WITHOUT_NINTH.match(phone_number.to_s))&.captures&.first.to_i
    match ? area_code <= 30 : area_code >= 31
  end

  def ninth_digit_groups
    ids_by_key = Hash.new { |hash, key| hash[key] = [] }
    account.contacts.where.not(phone_number: [nil, '']).in_batches(of: BATCH_SIZE) do |batch|
      batch.pluck(:id, :phone_number).each do |id, phone_number|
        key = self.class.mobile_key(phone_number)
        ids_by_key[key] << id if key
      end
    end
    ids_by_key.values.select { |ids| ids.size > 1 }.first(MAX_GROUPS)
  end

  def email_groups
    lower_email = Arel::Nodes::NamedFunction.new('LOWER', [Contact.arel_table[:email]])
    emails = account.contacts.where.not(email: [nil, '']).group(lower_email)
                    .having(Arel.star.count.gt(1)).limit(MAX_GROUPS).pluck(lower_email)
    return [] if emails.empty?

    account.contacts.where(lower_email.in(emails)).pluck(:id, lower_email)
           .group_by(&:last).values.map { |pairs| pairs.map(&:first) }
  end

  # [{ reason: 'ninth_digit' | 'email', contacts: [Contact] }]
  def groups
    found = ninth_digit_groups.map { |ids| ['ninth_digit', ids] }
    found += email_groups.map { |ids| ['email', ids] } if found.size < MAX_GROUPS
    found = found.first(MAX_GROUPS)
    contacts = account.contacts.where(id: found.flat_map(&:last)).index_by(&:id)
    found.map { |reason, ids| { reason: reason, contacts: ids.filter_map { |id| contacts[id] } } }
  end
end
