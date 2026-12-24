# == Schema Information
#
# Table name: zapsign_documents
#
#  id              :bigint           not null, primary key
#  answers         :jsonb            not null
#  doc_token       :string           not null
#  name            :string           not null
#  sent_by         :string
#  sign_url        :string
#  signed_at       :datetime
#  status          :string           default("pending"), not null
#  template_token  :string           not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  contact_id      :bigint
#  conversation_id :bigint           not null
#
# Indexes
#
#  index_zapsign_documents_on_account_id_and_doc_token  (account_id,doc_token) UNIQUE
#  index_zapsign_documents_on_contact_id                (contact_id)
#  index_zapsign_documents_on_conversation_id           (conversation_id)
#

# A contract sent for signature through ZapSign from a conversation (the "Contratos" tab):
# the model it came from, the values filled in, the signing link and where it stands, kept up
# to date by ZapSign's webhook (Zapsign::WebhookJob).
class ZapsignDocument < ApplicationRecord
  include KzContractCancel

  STATUSES = %w[pending signed refused deleted canceled].freeze

  belongs_to :account
  belongs_to :conversation
  belongs_to :contact, optional: true

  validates :doc_token, presence: true, uniqueness: { scope: :account_id }
  validates :template_token, :name, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :latest_first, -> { order(created_at: :desc) }
end
