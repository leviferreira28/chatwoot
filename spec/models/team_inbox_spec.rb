require 'rails_helper'

RSpec.describe TeamInbox do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:team) { create(:team, account: account) }
  let(:agent) { create(:user, account: account, role: :agent) }

  before { create(:team_member, team: team, user: agent) }

  it 'gives the team members the channel and takes it away when the team leaves it' do
    team.serve_inbox!(inbox)
    expect(inbox.reload.members).to contain_exactly(agent)

    team.assign_inboxes([])
    expect(inbox.reload.members).to be_empty
  end

  it 'follows who joins and leaves a team that serves the channel' do
    team.serve_inbox!(inbox)
    newcomer = create(:user, account: account, role: :agent)

    team.add_members([newcomer.id])
    expect(inbox.reload.members).to contain_exactly(agent, newcomer)

    team.remove_members([agent.id])
    expect(inbox.reload.members).to contain_exactly(newcomer)
  end

  it 'keeps an agent who is still in another team of the channel' do
    other_team = create(:team, account: account)
    create(:team_member, team: other_team, user: agent)
    inbox.assign_teams([team.id, other_team.id])

    inbox.assign_teams([other_team.id])

    expect(inbox.reload.members).to contain_exactly(agent)
  end

  it 'stops being the default team when taken off the channel' do
    inbox.update!(auto_assignment_config: { 'default_team_id' => team.id })
    expect(team.inboxes).to include(inbox)

    inbox.assign_teams([])

    expect(inbox.reload.auto_assignment_config['default_team_id']).to be_nil
  end

  it 'leaves agents who reached the channel before teams alone when a team starts serving it' do
    earlier_agent = create(:user, account: account, role: :agent)
    create(:inbox_member, inbox: inbox, user: earlier_agent)

    team.serve_inbox!(inbox)

    expect(inbox.reload.members).to contain_exactly(earlier_agent, agent)
  end

  it 'takes the channel away from the members of a deleted team' do
    team.serve_inbox!(inbox)

    team.destroy!

    expect(inbox.reload.members).to be_empty
  end

  it 'refuses a channel of another account' do
    other_inbox = create(:inbox)

    expect(described_class.new(team: team, inbox: other_inbox)).not_to be_valid
  end

  it "makes the channel one of the team's when a conversation is handed to it" do
    conversation = create(:conversation, account: account, inbox: inbox)

    conversation.update!(team: team)

    expect(team.inboxes).to include(inbox)
    expect(inbox.reload.members).to contain_exactly(agent)
  end
end
