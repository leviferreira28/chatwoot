# Settings › Modelos (administrators): create a WhatsApp message template, with a draft from
# the AI if wanted, send it to Meta for approval, follow its status and delete templates.
# Only official WhatsApp (Cloud API) channels have templates.
class Api::V1::Accounts::TemplateSubmissionsController < Api::V1::Accounts::BaseController
  RECENT_LIMIT = 100

  before_action :check_admin_authorization?
  before_action :fetch_channel, only: [:create, :remove]

  def index
    submissions = Current.account.template_submissions.includes(:user).order(created_at: :desc).limit(RECENT_LIMIT)
    render json: { payload: submissions.map(&:push_data) }
  end

  def create
    builder = Whatsapp::Templates::Builder.new(form_params)
    builder.validate!
    handle = builder.media_header? ? upload_header(builder) : nil
    answer = Whatsapp::Templates::Manager.new(channel: @channel).create(builder.request_body(header_handle: handle))
    submission = record_submission(builder, answer)
    render json: submission.push_data
  end

  # A draft from the AI, to review in the form before sending
  def draft
    draft = Whatsapp::Templates::AiWriter.new(account: Current.account, description: params.require(:description),
                                              draft: params[:draft]&.to_unsafe_h, rejected_reason: params[:rejected_reason]).perform
    render json: draft
  end

  def remove
    name = params.require(:name)
    Whatsapp::Templates::Manager.new(channel: @channel).delete(name)
    Current.account.template_submissions.where(inbox_id: @inbox.id, name: name).destroy_all
    head :ok
  end

  rescue_from Whatsapp::Templates::Builder::Error, Whatsapp::Templates::AiWriter::Error do |error|
    render_could_not_create_error(error.message)
  end

  private

  def fetch_channel
    @inbox = Current.account.inboxes.find(params.require(:inbox_id))
    @channel = @inbox.channel
    return if @channel.is_a?(Channel::Whatsapp) && @channel.provider == 'whatsapp_cloud'

    render_could_not_create_error(I18n.t('message_templates.errors.channel'))
  end

  # Multipart (with a header file) sends the form as JSON text; otherwise it comes as an object
  def form_params
    form = params.require(:form)
    form.is_a?(String) ? JSON.parse(form) : form.to_unsafe_h
  rescue JSON::ParserError
    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.form')
  end

  def upload_header(builder)
    file = params[:header_file]
    raise Whatsapp::Templates::Builder::Error, I18n.t('message_templates.errors.media_missing') if file.blank?

    Whatsapp::Templates::MediaUploader.new(channel: @channel, file: file, format: builder.header_format).perform
  end

  def record_submission(builder, answer)
    Current.account.template_submissions.create!(
      inbox: @inbox, user: Current.user, name: builder.name, language: builder.language,
      category: answer['category'].presence || builder.category, status: answer['status'].presence || 'PENDING',
      meta_template_id: answer['id'], payload: form_params.except('header_file'), status_checked_at: Time.current
    )
  end
end
