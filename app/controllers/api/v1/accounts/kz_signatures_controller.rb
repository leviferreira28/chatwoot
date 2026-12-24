# "Contratos" (conversation side tab) with the KzSign: the active models, a
# model's fields filled from what KzChat knows about the customer (Zapsign::Prefill, the
# model's fixed values first), the contact's contracts and sending a new one, from a model or
# a PDF already filled in (what the customer goes through may be changed for that send). Any
# agent who can see the conversation may send; who sent it and administrators may cancel.
class Api::V1::Accounts::KzSignaturesController < Api::V1::Accounts::BaseController
  include KzSignatureFeature

  # Without these the contract can't be identified
  REQUIRED_VARIABLES = %w[nome_cliente cpf_cnpj_cliente].freeze

  before_action :fetch_conversation, only: [:template, :index, :create]

  def status
    render json: { enabled: KzSignatureSetting.for(Current.account).ready? }
  end

  def templates
    render json: { payload: Current.account.kz_signature_templates.active.by_name.map { |template| template.slice(:id, :name) },
                   default_options: KzSignatureTemplate::OPTIONS }
  end

  def template
    template = Current.account.kz_signature_templates.active.find(params[:id])
    prefill = Zapsign::Prefill.new(@conversation)
    render json: { id: template.id, name: template.name, fields: prefill.fields(inputs(template), fixed: template.fixed_values),
                   signer_name: prefill.values['nome'].to_s, options: template.settings, email: @conversation.contact&.email.to_s }
  end

  # The contracts of the conversation's contact, from any conversation
  def index
    scope = Current.account.kz_signature_requests.latest_first.limit(20)
    scope = @conversation.contact_id ? scope.where(contact_id: @conversation.contact_id) : scope.where(conversation: @conversation)
    render json: { payload: scope.map { |request| present(request) } }
  end

  def create
    return render json: { error: I18n.t('zapsign.errors.pdf') }, status: :unprocessable_entity if params[:file] && !valid_pdf?

    request = KzSignature::SendService.new(conversation: @conversation, signer_name: params.require(:signer_name).to_s.strip,
                                           sent_by: Current.user.available_name, message_sender: Current.user,
                                           options: send_options, **source_params).perform
    render json: present(request)
  rescue KzSignature::SendService::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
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
    return { pdf: params[:file].read, name: params.require(:template_name).to_s } if params[:file]

    { template: Current.account.kz_signature_templates.active.find(params.require(:template_id)),
      answers: params.require(:answers).map { |answer| answer.permit(:variable, :value).to_h } }
  end

  # The options changed for this send (multipart: JSON text); only the known ones, true or false
  def send_options
    raw = params[:options]
    raw = JSON.parse(raw) if raw.is_a?(String)
    raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
    raw.to_h.slice(*KzSignatureTemplate::OPTIONS.keys).transform_values { |value| ActiveModel::Type::Boolean.new.cast(value) == true }
  rescue JSON::ParserError
    {}
  end

  def valid_pdf?
    params[:file].respond_to?(:read) && params[:file].content_type == 'application/pdf' && params[:file].size <= 10.megabytes
  end

  def present(request)
    status = request.status == 'pending' && !request.open? ? 'expired' : request.status
    request.slice(:id, :name, :sent_by, :signed_at, :created_at, :expires_at, :signed_sha256)
           .merge(status: status, sign_url: request.link_url, conversation_id: request.conversation.display_id,
                  signed_pdf_url: signed_pdf_url(request), cancelable: request.cancelable_by?(Current.user))
  end

  def signed_pdf_url(request)
    return unless request.signed_pdf.attached?

    Rails.application.routes.url_helpers.rails_blob_url(request.signed_pdf, only_path: true)
  end
end
