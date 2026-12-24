# The contract models of the KzSign (administrators): a .docx with {{variables}},
# read by kzsign when uploaded, its fixed values and what the customer goes through to sign.
class Api::V1::Accounts::KzSignatureTemplatesController < Api::V1::Accounts::BaseController
  include KzSignatureFeature

  before_action :check_admin_authorization?
  before_action :fetch_template, only: [:update, :destroy]

  def index
    render json: { payload: Current.account.kz_signature_templates.by_name.map { |template| present(template) } }
  end

  def create
    template = Current.account.kz_signature_templates.new(template_params)
    return render_file_error unless attach_file(template)

    template.save!
    render json: present(template)
  rescue KzSignature::Client::Error => e
    render json: { error: I18n.t('kz_signature.errors.docx', error: e.message) }, status: :unprocessable_entity
  end

  def update
    @template.assign_attributes(template_params)
    return render_file_error if params[:file].present? && !attach_file(@template)

    @template.save!
    render json: present(@template)
  rescue KzSignature::Client::Error => e
    render json: { error: I18n.t('kz_signature.errors.docx', error: e.message) }, status: :unprocessable_entity
  end

  def destroy
    @template.destroy!
    head :ok
  end

  private

  def fetch_template
    @template = Current.account.kz_signature_templates.find(params[:id])
  end

  # Multipart: fixed_values and options come as JSON text
  def template_params
    values = params.permit(:name, :active, :ai_group).to_h
    values[:fixed_values] = json_param(:fixed_values) if params.key?(:fixed_values)
    values[:options] = json_param(:options) if params.key?(:options)
    values
  end

  def json_param(key)
    value = params[key]
    value.is_a?(String) ? JSON.parse(value) : value.to_unsafe_h
  rescue JSON::ParserError
    nil
  end

  # A .docx up to MAX_FILE_SIZE; its variables come from kzsign
  def attach_file(template)
    file = params[:file]
    return false unless file.respond_to?(:read) && file.size <= KzSignatureTemplate::MAX_FILE_SIZE && file.original_filename.to_s.end_with?('.docx')

    data = file.read
    template.variables = KzSignature::Client.new.variables(data)
    template.file.attach(io: StringIO.new(data), filename: file.original_filename, content_type: KzSignatureTemplate::DOCX_TYPE)
    true
  end

  def render_file_error
    render json: { error: I18n.t('kz_signature.errors.file') }, status: :unprocessable_entity
  end

  def present(template)
    template.slice(:id, :name, :variables, :fixed_values, :active, :ai_group)
            .merge(options: template.settings, file_name: template.file.filename.to_s)
  end
end
