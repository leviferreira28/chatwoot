# Every minute: warns the owner of each appointment whose time has come, in the dashboard
# (sound, a card with "Iniciar conversa", "Lembrar em 15 min" and "Concluir"). An owner who is
# offline sees the late ones when opening the dashboard.
class Appointments::NotifyDueJob < ApplicationJob
  queue_as :scheduled_jobs

  BATCH_SIZE = 200

  def perform
    Appointment.due_for_warning.includes(:user, :contact, :conversation).limit(BATCH_SIZE).each do |appointment|
      appointment.update_columns(notified_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
      ActionCableBroadcastJob.perform_later([appointment.user.pubsub_token], 'appointment.due', appointment.push_data)
    end
  end
end
