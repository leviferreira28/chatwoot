require 'rails_helper'

RSpec.describe AiAgents::Intake do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: nil, status: :open) }
  let!(:katia) { account.ai_agents.create!(name: 'Katia', role: 'triagem') }
  let(:session) { AiAgents::Session.new(conversation) }

  # What is saved now: the services write through their own copies
  def saved_session
    AiAgents::Session.new(conversation)
  end

  before { AiAgents::ChannelAssignment.new(account: account, assignments: [{ inbox_id: inbox.id, ai_agent_id: katia.id }]).perform }

  def incoming(content = 'oi')
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: content)
  end

  it 'starts the AI on a customer message, moves the conversation to Automação and schedules the turn' do
    message = incoming

    expect { described_class.new(message).perform }.to have_enqueued_job(AiAgents::ReplyJob).with(conversation.id, message.id)
    expect(saved_session.active?).to be(true)
    expect(saved_session.agent).to eq(katia)
    expect(conversation.reload.status).to eq('pending')
  end

  it 'stays out of a conversation a person took or answered' do
    conversation.update!(assignee: create(:user, account: account))
    expect { described_class.new(incoming).perform }.not_to have_enqueued_job(AiAgents::ReplyJob)

    conversation.update!(assignee: nil)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :outgoing,
                     sender: create(:user, account: account), content: 'Bom dia!')
    expect { described_class.new(incoming).perform }.not_to have_enqueued_job(AiAgents::ReplyJob)
    expect(saved_session.fresh?).to be(true)
  end

  it 'starts new conversations of the channel in Automação, out of the distribution to people' do
    new_conversation = create(:conversation, account: account, inbox: inbox, assignee: nil)

    expect(new_conversation.status).to eq('pending')
    expect(inbox.active_bot?).to be(true)
    katia.update!(active: false)
    expect(inbox.reload.active_bot?).to be(false)
  end

  it 'keeps a conversation a person started with people' do
    agent = create(:user, account: account)
    create(:inbox_member, user: agent, inbox: inbox)

    expect(create(:conversation, account: account, inbox: inbox, assignee: agent).status).to eq('open')
  end

  it 'gives a pending conversation back to people when the AI stays out' do
    conversation.update!(status: :pending)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :outgoing,
                     sender: create(:user, account: account), content: 'Bom dia!')

    described_class.new(incoming).perform

    expect(conversation.reload.status).to eq('open')
  end

  it 'stops when a person answers the customer, and does nothing in a channel without AI' do
    session.start!(katia)
    reply = create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :outgoing,
                             sender: create(:user, account: account), content: 'Assumi aqui')

    described_class.new(reply).perform
    expect(saved_session.active).to be(false)

    other = create(:message, account: account, conversation: create(:conversation, account: account), message_type: :incoming)
    expect { described_class.new(other).perform }.not_to have_enqueued_job(AiAgents::ReplyJob)
  end
end
