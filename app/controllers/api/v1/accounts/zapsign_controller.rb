# "Contratos" (conversation side tab): the ZapSign models, a model's fields filled from what
# KzChat knows about the customer (Zapsign::Prefill), the contracts sent to the contact and
# sending a new one. Any agent who can see the conversation may send; the ZapSign key is the
# account's credential.
class Api::V1::Accounts::ZapsignController < Api::V1::Accounts::BaseController
  before_action :fetch_client, except: [:status]
  before_action :fetch_conversation, only: [:template, :documents, :create]

  def status
    render json: { enabled: Zapsign::Client.for(Current.account).present? }
  end

  def templates
    render json: { payload: @client.templates.map { |template| template.slice('token', 'name') } }
  end

  def template
    template = @client.template(params[:token])
    prefill = Zapsign::Prefill.new(@conversation)
    render json: { token: template['token'], name: template['name'], fields: prefill.fields(template['inputs']),
                   signer_name: prefill.values['nome'].to_s, phone: @conversation.contact&.phone_number.to_s }
  end

  # The contracts of the conversation's contact, from any conversation
  def documents
    scope = Current.account.zapsign_documents.latest_first.limit(20)
    scope = @conversation.contact_id ? scope.where(contact_id: @conversation.contact_id) : scope.where(conversation: @conversation)
    render json: { payload: scope.map { |document| present(document) }, signer_name: Zapsign::Prefill.new(@conversation).values['nome'].to_s }
  end

  # From a model (template_token, answers) or from a PDF already filled in (file, name)
  def create
    return render json: { error: I18n.t('zapsign.errors.pdf') }, status: :unprocessable_entity if params[:file] && !valid_pdf?

    document = Zapsign::SendContractService.new(conversation: @conversation, signer_name: params.require(:signer_name).to_s.strip,
                                                sent_by: Current.user.available_name, message_sender: Current.user, **source_params).perform
    render json: present(document)
  rescue Zapsign::SendContractService::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def fetch_client
    @client = Zapsign::Client.for(Current.account)
    render json: { error: I18n.t('zapsign.errors.no_credential') }, status: :unprocessable_entity if @client.nil?
  end

  def fetch_conversation
    @conversation = Current.account.conversations.find_by!(display_id: params.require(:conversation_id))
    authorize(@conversation, :show?)
  end

  def source_params
    if params[:file]
      { template_token: Zapsign::SendContractService::PDF_SOURCE, template_name: params.require(:template_name), pdf: params[:file].read }
    else
      { template_token: params.require(:template_token), template_name: params.require(:template_name),
        answers: params.require(:answers).map { |answer| answer.permit(:variable, :value).to_h } }
    end
  end

  # ZapSign takes PDFs of up to 10 MB
  def valid_pdf?
    params[:file].respond_to?(:read) && params[:file].content_type == 'application/pdf' && params[:file].size <= 10.megabytes
  end

  def present(document)
    document.slice(:id, :name, :status, :sign_url, :sent_by, :signed_at, :created_at).merge(conversation_id: document.conversation.display_id)
  end

  rescue_from Zapsign::Client::Error do |error|
    render json: { error: I18n.t('zapsign.errors.api', error: error.message) }, status: :unprocessable_entity
  end
end
