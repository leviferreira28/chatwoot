# "Agendamentos": each agent sees their own; administrators see everyone's. An appointment is
# for a contact and, when made from a conversation, for that conversation too, which then
# shows the pending return until the appointment is done.
class Api::V1::Accounts::AppointmentsController < Api::V1::Accounts::BaseController
  DEFAULT_TIME_ZONE = 'America/Bahia'.freeze

  before_action :fetch_appointment, except: [:index, :create]

  def index
    appointments = visible_appointments.includes(:user, :contact, :conversation)
    appointments = appointments.where(user_id: params[:user_id]) if params[:user_id].present? && administrator?
    appointments = appointments.where(status: params[:status]) if Appointment.statuses.key?(params[:status])
    appointments = appointments.where(contact_id: params[:contact_id]) if params[:contact_id].present?
    render json: appointments.order(:due_at).limit(Appointment::LIST_LIMIT).map(&:push_data)
  end

  def create
    appointment = Current.account.appointments.create!(
      user: Current.user, created_by: Current.user, contact: chosen_contact, conversation: chosen_conversation,
      due_at: due_at_param, description: params.require(:description).to_s.strip
    )
    after_scheduling(appointment)
    render json: appointment.push_data
  end

  def update
    @appointment.update!(due_at: due_at_param, description: params.require(:description).to_s.strip, notified_at: nil)
    render json: @appointment.push_data
  end

  def destroy
    @appointment.destroy!
    head :ok
  end

  def done
    @appointment.finish!
    render json: @appointment.push_data
  end

  # "Lembrar em 15 min"
  def remind_again
    @appointment.remind_again!
    render json: @appointment.push_data
  end

  private

  def administrator?
    Current.account_user.administrator?
  end

  def visible_appointments
    administrator? ? Current.account.appointments : Current.account.appointments.where(user: Current.user)
  end

  def fetch_appointment
    @appointment = visible_appointments.find(params[:id])
  end

  def chosen_conversation
    return if params[:conversation_id].blank?

    @chosen_conversation ||= Conversations::PermissionFilterService.new(
      Current.account.conversations.where(display_id: params[:conversation_id]), Current.user, Current.account
    ).perform.first!
  end

  def chosen_contact
    chosen_conversation&.contact || Current.account.contacts.find(params.require(:contact_id))
  end

  def due_at_param
    due_at = Time.zone.at(params.require(:due_at).to_i)
    raise ActionController::BadRequest, 'due_at' if due_at.year < 2000

    due_at
  end

  # From a conversation: the activity note and, if asked, the conversation leaves the list
  # until the time ("Suspender até")
  def after_scheduling(appointment)
    conversation = appointment.conversation
    return if conversation.blank?

    time = appointment.due_at.in_time_zone(Current.account.reporting_timezone.presence || DEFAULT_TIME_ZONE).strftime('%d/%m %H:%M')
    conversation.messages.create!(account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
                                  content: I18n.t('conversations.callback.scheduled', agent: Current.user.available_name,
                                                                                       time: time, note: appointment.description))
    return unless ActiveModel::Type::Boolean.new.cast(params[:hide_until_due]) && conversation.open?

    conversation.update!(status: :snoozed, snoozed_until: appointment.due_at)
  end
end
