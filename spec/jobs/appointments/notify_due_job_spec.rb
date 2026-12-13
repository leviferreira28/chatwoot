require 'rails_helper'

RSpec.describe Appointments::NotifyDueJob do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }

  # Creating the account and the user also broadcasts; only 'appointment.due' counts here
  before { allow(ActionCableBroadcastJob).to receive(:perform_later) }

  it 'warns the owner once when the time comes, and again after "remind in 15 min"' do
    appointment = create(:appointment, account: account, user: agent, due_at: 1.minute.ago)
    create(:appointment, account: account, user: agent, due_at: 1.hour.from_now)

    described_class.perform_now
    described_class.perform_now

    expect(ActionCableBroadcastJob).to have_received(:perform_later)
      .with([agent.pubsub_token], 'appointment.due', hash_including(id: appointment.id)).once

    # The job saved notified_at with update_columns; read it back as the controller does
    appointment.reload.remind_again!
    travel_to(16.minutes.from_now) { described_class.perform_now }

    expect(ActionCableBroadcastJob).to have_received(:perform_later).with(anything, 'appointment.due', anything).twice
  end

  it 'does not warn about appointments already done' do
    create(:appointment, account: account, user: agent, due_at: 1.minute.ago, status: :done)

    described_class.perform_now

    expect(ActionCableBroadcastJob).not_to have_received(:perform_later).with(anything, 'appointment.due', anything)
  end
end
