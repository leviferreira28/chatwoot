require 'rails_helper'

RSpec.describe AutoAssignment::QueueOpeningJob do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account, enable_auto_assignment: true) }
  let(:opening) { Time.find_zone('America/Bahia').local(2026, 12, 14, 8, 0) } # a Monday

  before do
    account.enable_features('assignment_v2')
    account.save!
    create(:inbox_assignment_policy, inbox: inbox, assignment_policy: create(:assignment_policy, account: account, enabled: true))
  end

  it 'distributes the waiting conversations when a team opens' do
    create(:team, account: account, business_hours_enabled: true, business_hours_timezone: 'America/Bahia',
                  business_hours: [{ 'day_of_week' => 1, 'closed' => false, 'open' => '08:00', 'close' => '18:00' }])
    allow(AutoAssignment::AssignmentJob).to receive(:enqueue_for_inbox)

    described_class.perform_now(opening)

    expect(AutoAssignment::AssignmentJob).to have_received(:enqueue_for_inbox).with(inbox.id)
  end

  it 'does nothing while the queues stay as they were' do
    create(:team, account: account, business_hours_enabled: true, business_hours_timezone: 'America/Bahia',
                  business_hours: [{ 'day_of_week' => 1, 'closed' => false, 'open' => '08:00', 'close' => '18:00' }])
    allow(AutoAssignment::AssignmentJob).to receive(:enqueue_for_inbox)

    described_class.perform_now(opening + 10.minutes)

    expect(AutoAssignment::AssignmentJob).not_to have_received(:enqueue_for_inbox)
  end
end
