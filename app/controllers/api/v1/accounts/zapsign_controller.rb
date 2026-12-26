# "Contratos" (conversation side tab): the ZapSign models, a model's fields filled from what
# KzChat knows about the customer (Zapsign::Prefill), the contracts sent to the contact and
# sending a new one. Any agent who can see the conversation may send; the ZapSign key is the
# account's credential. Without a conversation a model's fields come empty (Ferramentas ›
# ZapSign, where the fixed values of each model are set).
class Api::V1::Accounts::ZapsignController < Api::V1::Accounts::BaseController
  include OpenConversationRequired
  before_action :fetch_client, except: [:status, :cancel]
  before_action :fetch_conversation, only: [:documents, :create]
  before_action :ensure_open_conversation, only: [:create]

  def status
    render json: { enabled: Zapsign::Client.for(Current.account).present? }
  end

  def templates
    render json: { payload: @client.templates.map { |template| template.slice('token', 'name') } }
  end

  def template
    template = @client.template(params[:token])
    return render json: { token: template['token'], name: template['name'], fields: blank_fields(template) } if params[:conversation_id].blank?

    fetch_conversation
    render_prefilled(template)
  end

  # The contracts of the conversation's contact, from any conversation
  def documents
    scope = Current.account.zapsign_documents.latest_first.limit(20)
    scope = @conversation.contact_id ? scope.where(contact_id: @conversation.contact_id) : scope.where(conversation: @conversation)
    render json: { payload: scope.map { |document| present(document) }, signer_name: Zapsign::Prefill.new(@conversation).values['nome'].to_s }
  end

  # From a model (template_token, answers) or from a PDF already filled in (file, name)
  def create
    return render json: { error: I18n.t('zapsign.errors.pdf') }, status: :unprocessable_entity if params[:file] && !document.valid?

    document = Zapsign::SendContractService.new(conversation: @conversation, signer_name: params.require(:signer_name).to_s.strip,
                                                sent_by: Current.user.available_name, message_sender: Current.user, **source_params).perform
    render json: present(document)
  rescue Zapsign::SendContractService::Error, KzSignature::Client::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # Who sent it and administrators; ZapSign deletes the document so its link stops working
  def cancel
    document = Current.account.zapsign_documents.find(params[:id])
    authorize(document.conversation, :show?)
    KzSignature::CancelService.new(contract: document, user: Current.user, reason: params[:reason].to_s,
                                   notify_customer: ActiveModel::Type::Boolean.new.cast(params[:notify_customer])).perform
    render json: present(document)
  rescue KzSignature::CancelService::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  # Models and contracts can still be read while ZapSign is off; sending is what stops (the
  # Contratos tab hides it by the status, and Zapsign::SendContractService refuses)
  def fetch_client
    @client = Zapsign::Client.for(Current.account, even_off: true)
    render json: { error: I18n.t('zapsign.errors.no_credential') }, status: :unprocessable_entity if @client.nil?
  end

  def fetch_conversation
    @conversation = Current.account.conversations.find_by!(display_id: params.require(:conversation_id))
    authorize(@conversation, :show?)
  end

  # The model's fields filled for the conversation, the model's fixed values first
  def render_prefilled(template)
    prefill = Zapsign::Prefill.new(@conversation)
    fixed = AgentToolSetting.for(Current.account).contract_fixed_values(template['token'])
    render json: { token: template['token'], name: template['name'], fields: prefill.fields(template['inputs'], fixed: fixed),
                   signer_name: prefill.values['nome'].to_s, phone: @conversation.contact&.phone_number.to_s }
  end

  def blank_fields(template)
    Array(template['inputs']).sort_by { |input| input['order'].to_i }.map do |input|
      { variable: input['variable'], label: input['label'].presence || input['variable'].to_s.delete('{}') }
    end
  end

  def source_params
    if params[:file]
      { template_token: Zapsign::SendContractService::PDF_SOURCE, template_name: params.require(:template_name), pdf: document.pdf }
    else
      { template_token: params.require(:template_token), template_name: params.require(:template_name),
        answers: params.require(:answers).map { |answer| answer.permit(:variable, :value).to_h } }
    end
  end

  # The contract attached already filled in (ZapSign takes PDFs of up to 10 MB): a PDF, or a Word
  # file kzsign turns into PDF
  def document
    @document ||= KzSignature::AttachedDocument.new(params[:file])
  end

  def present(document)
    document.slice(:id, :name, :status, :sign_url, :sent_by, :signed_at, :created_at)
            .merge(conversation_id: document.conversation.display_id, cancelable: document.cancelable_by?(Current.user))
  end

  rescue_from Zapsign::Client::Error do |error|
    render json: { error: I18n.t('zapsign.errors.api', error: error.message) }, status: :unprocessable_entity
  end
end
