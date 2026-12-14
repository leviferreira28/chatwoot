require 'rails_helper'

RSpec.describe Contacts::DuplicateFinder do
  let(:account) { create(:account) }
  let(:finder) { described_class.new(account: account) }

  it 'pairs a mobile saved with and without the ninth digit' do
    with_nine = create(:contact, account: account, phone_number: '+5575999990000')
    without_nine = create(:contact, account: account, phone_number: '+557599990000')
    create(:contact, account: account, phone_number: '+557532210000') # landline, not a mobile
    create(:contact, account: account, phone_number: '+5571999990000') # another area code

    expect(finder.ninth_digit_groups).to contain_exactly(contain_exactly(with_nine.id, without_nine.id))
  end

  it 'pairs a mobile saved without the country code' do
    right = create(:contact, account: account, phone_number: '+557592511474')
    missing_country = create(:contact, account: account, phone_number: '+75992511474')

    expect(finder.ninth_digit_groups).to contain_exactly(contain_exactly(right.id, missing_country.id))
    expect(described_class.whatsapp_form?(missing_country.phone_number)).to be(false)
  end

  it 'pairs contacts with the same e-mail in any case' do
    first = create(:contact, account: account, email: 'maria@kznet.com.br')
    second = create(:contact, account: account)
    # Contacts validate the e-mail in any case today; older records may still share one
    second.update_columns(email: 'Maria@KzNet.com.br') # rubocop:disable Rails/SkipsModelValidations

    expect(finder.groups).to contain_exactly(a_hash_including(reason: 'email', contacts: contain_exactly(first, second)))
  end

  it 'knows which form WhatsApp uses' do
    expect(described_class.whatsapp_form?('+5511999990000')).to be(true)
    expect(described_class.whatsapp_form?('+551199990000')).to be(false)
    expect(described_class.whatsapp_form?('+557599990000')).to be(true)
    expect(described_class.whatsapp_form?('+5575999990000')).to be(false)
  end
end
