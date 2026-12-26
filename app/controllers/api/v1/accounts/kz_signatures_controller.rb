# "Contratos" (conversation side tab) with the KzSign: the active models, a
# model's fields filled from what KzChat knows about the customer (Zapsign::Prefill, the
# model's fixed values first), the contact's contracts and sending a new one, from a model or
# a PDF already filled in (what the customer goes through is set in Integração › KzSign). Any
# agent who can see the conversation may send; who sent it and administrators may cancel.
class Api::V1::Accounts::KzSignaturesController < Api::V1::Accounts::BaseController
  include OpenConversationRequired
  include KzSignatureFeature

  # Without these the contract can't be identified
  REQUIRED_VARIABLES = %w[nome_cliente cpf_cnpj_cliente].freeze

  before_action :fetch_conversation, only: [:template, :index, :create]
  before_action :ensure_open_conversation, only: [:create]

  def status
    render json: { enabled: KzSignatureSetting.for(Current.account).ready? }
  end

  def templates
    render json: { payload: Current.account.kz_signature_templates.active.by_name.map { |template| template.slice(:id, :name) },
                   pdf_options: KzSignatureSetting.for(Current.account).pdf_settings }
  end

  def template
    template = Current.account.kz_signature_templates.active.find(params[:id])
    prefill = Zapsign::Prefill.new(@conversation)
    render json: { id: template.id, name: template.name, fields: prefill.fields(inputs(template), fixed: template.fixed_values),
                   signer_name: prefill.values['nome'].to_s }
  end

  # The contracts of the conversation's contact, from any conversation
  def index
    scope = Current.account.kz_signature_requests.latest_first.limit(20)
    scope = @conversation.contact_id ? scope.where(contact_id: @conversation.contact_id) : scope.where(conversation: @conversation)
    render json: { payload: scope.map { |request| present(request) } }
  end

  def create
    return render json: { error: I18n.t('zapsign.errors.pdf') }, status: :unprocessable_entity if params[:file] && !document.valid?

    request = KzSignature::SendService.new(conversation: @conversation, signer_name: params.require(:signer_name).to_s.strip,
                                           sent_by: Current.user.available_name, message_sender: Current.user,
                                           **source_params).perform
    render json: present(request)
  rescue KzSignature::SendService::Error, KzSignature::Client::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # The client's name written in a PDF the agent is about to send, to fill the signer's name
  # (empty when the PDF has none)
  def pdf_signer
    return render json: { error: I18n.t('zapsign.errors.pdf') }, status: :unprocessable_entity unless document.valid?

    render json: { name: KzSignature::ContractText.new(document.pdf).name }
  rescue KzSignature::Client::Error
    render json: { name: '' }
  end

  def cancel
    contract = Current.account.kz_signature_requests.find(params[:id])
    authorize(contract.conversation, :show?)
    KzSignature::CancelService.new(contract: contract, user: Current.user, reason: params[:reason].to_s,
                                   notify_customer: ActiveModel::Type::Boolean.new.cast(params[:notify_customer])).perform
    render json: present(contract)
  rescue KzSignature::CancelService::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # The team approves the identity the AI did not confirm: the customer signs with the photos sent
  def approve_identity
    contract = Current.account.kz_signature_requests.find(params[:id])
    authorize(contract.conversation, :show?)
    KzSignature::IdentityApproval.new(contract: contract, user: Current.user).perform
    render json: present(contract)
  rescue KzSignature::IdentityApproval::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def fetch_conversation
    @conversation = Current.account.conversations.find_by!(display_id: params.require(:conversation_id))
    authorize(@conversation, :show?)
  end

  def inputs(template)
    Array(template.variables).each_with_index.map do |variable, index|
      { 'variable' => "{{#{variable}}}", 'label' => variable.to_s.tr('_', ' ').capitalize, 'order' => index,
        'required' => REQUIRED_VARIABLES.include?(variable) }
    end
  end

  def source_params
    return { pdf: document.pdf, name: params.require(:template_name).to_s } if params[:file]

    { template: Current.account.kz_signature_templates.active.find(params.require(:template_id)),
      answers: params.require(:answers).map { |answer| answer.permit(:variable, :value).to_h } }
  end

  # The contract attached already filled in: a PDF, or a Word file kzsign turns into PDF
  def document
    @document ||= KzSignature::AttachedDocument.new(params[:file])
  end

  def present(request)
    status = request.status == 'pending' && !request.open? ? 'expired' : request.status
    request.slice(:id, :name, :sent_by, :signed_at, :created_at, :expires_at, :signed_sha256)
           .merge(status: status, sign_url: request.link_url, conversation_id: request.conversation.display_id,
                  signed_pdf_url: signed_pdf_url(request), cancelable: request.cancelable_by?(Current.user),
                  identity: identity_of(request))
  end

  # The AI check holding the signature (mismatch or locked) and whether this user may approve it
  def identity_of(request)
    approval = KzSignature::IdentityApproval.new(contract: request, user: Current.user)
    { state: KzSignature::IdentityGate.new(request).state, approvable: approval.approvable? && request.cancelable_by?(Current.user) }
  end

  def signed_pdf_url(request)
    return unless request.signed_pdf.attached?

    Rails.application.routes.url_helpers.rails_blob_url(request.signed_pdf, only_path: true)
  end
end
