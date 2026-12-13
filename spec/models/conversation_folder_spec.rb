require 'rails_helper'

RSpec.describe ConversationFolder do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:folder) { create(:conversation_folder, account: account, user: agent) }

  it 'is visible through a team the folder is shared with' do
    member = create(:user, account: account, role: :agent)
    team = create(:team, account: account)
    create(:team_member, team: team, user: member)
    folder.share_with!(user_ids: [], team_ids: [team.id])

    expect(described_class.visible_to(member)).to contain_exactly(folder)
  end

  it 'rejects sharing with someone outside the account' do
    stranger = create(:user)

    expect { folder.share_with!(user_ids: [stranger.id], team_ids: []) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it 'drops a conversation from every folder when it is resolved' do
    conversation = create(:conversation, account: account)
    folder.add_conversations!([conversation.id])

    conversation.update!(status: :resolved)

    expect(folder.items.count).to eq(0)
  end

  it 'keeps the conversation in the folder while it changes in other ways' do
    conversation = create(:conversation, account: account)
    folder.add_conversations!([conversation.id])

    conversation.update!(status: :pending)

    expect(folder.items.count).to eq(1)
  end

  it 'limits the number of folders per agent' do
    stub_const('ConversationFolder::MAX_PER_USER', 1)
    folder

    extra = build(:conversation_folder, account: account, user: agent)

    expect(extra).not_to be_valid
  end
end
