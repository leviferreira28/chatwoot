require 'rails_helper'

RSpec.describe Appointments::NotifyDueJob do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }

  it 'warns the owner once when the time comes, and again after "remind in 15 min"' do
    appointment = create(:appointment, account: account, user: agent, due_at: 1.minute.ago)
    create(:appointment, account: account, user: agent, due_at: 1.hour.from_now)

    expect { described_class.perform_now }
      .to have_enqueued_job(ActionCableBroadcastJob).with([agent.pubsub_token], 'appointment.due', hash_including(id: appointment.id)).once
    expect { described_class.perform_now }.not_to have_enqueued_job(ActionCableBroadcastJob)

    appointment.remind_again!
    travel_to(16.minutes.from_now) do
      expect { described_class.perform_now }.to have_enqueued_job(ActionCableBroadcastJob)
    end
  end

  it 'does not warn about appointments already done' do
    create(:appointment, account: account, user: agent, due_at: 1.minute.ago, status: :done)

    expect { described_class.perform_now }.not_to have_enqueued_job(ActionCableBroadcastJob)
  end
end
