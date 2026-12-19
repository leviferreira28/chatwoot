require 'rails_helper'

RSpec.describe AiAgents::MessageFilter do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account, phone_number: '+5577999990000') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }

  def message_with(content)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: content)
  end

  def filter_for(content, first: false)
    described_class.new(message: message_with(content), first: first).perform
  end

  before { AiAgentFilter.create_defaults(account) }

  it 'closes a first message that is only "ok" or emoji, and counts the match' do
    expect(filter_for('  OK ', first: true)).to have_attributes(pattern: 'ok', filter_action: 'close', hits: 1)
    expect(filter_for('👍🙏', first: true)).to have_attributes(match_type: 'only_emoji', filter_action: 'close')
  end

  it 'lets the same messages go to the AI in the middle of the conversation' do
    expect(filter_for('ok')).to be_nil
    expect(filter_for('👍')).to be_nil
    expect(filter_for('minha internet caiu', first: true)).to be_nil
  end

  it 'holds a filter only for its channels and phone numbers' do
    account.ai_agent_filters.find_by!(pattern: '/sair').update!(active: true, phones: ['77 99999-0000'])
    other = account.ai_agent_filters.create!(match_type: 'contains', pattern: 'teste', filter_action: 'ignore',
                                             inbox_ids: [create(:inbox, account: account).id])

    expect(filter_for('/sair')).to have_attributes(filter_action: 'close')
    expect(filter_for('isto é um teste')).to be_nil
    other.update!(inbox_ids: [inbox.id])
    expect(filter_for('isto é um teste')).to eq(other)
  end

  it 'does not run a test command for a number that is not a test one' do
    account.ai_agent_filters.find_by!(pattern: '/limpar').update!(active: true, phones: ['5577988887777'])

    expect(filter_for('/limpar')).to be_nil
  end
end
