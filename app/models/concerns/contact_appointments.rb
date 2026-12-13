# KzNet "Agendamentos": the returns and future services scheduled for the contact
module ContactAppointments
  extend ActiveSupport::Concern

  included do
    has_many :appointments, dependent: :destroy_async
  end
end
