# "Base de conhecimento" (administrators): what the agent's assistant answers from. An
# article is typed, read from a file (TXT, DOCX; a PDF's text comes read by the browser)
# or from a web page, which "refresh" reads again. Each article also says how the AI agents
# use it (always in the prompt or by consulta) and which agents read it; "import" brings the
# base exported from the old n8n table.
class Api::V1::Accounts::KnowledgeArticlesController < Api::V1::Accounts::BaseController
  LIST_LIMIT = 500
  FIELDS = [:title, :content, :agent_mode, :category, :group_name, :keywords, :priority, :content_format, :active, { agents: [] }].freeze
  AGENT_FIELDS = %i[agent_mode agents category group_name keywords priority content_format active].freeze

  before_action :check_admin_authorization?
  before_action :fetch_article, only: [:update, :destroy, :refresh]

  def index
    articles = Current.account.knowledge_articles.order(updated_at: :desc).limit(LIST_LIMIT)
    render json: { payload: articles.map { |article| present(article) } }
  end

  def create
    article = Current.account.knowledge_articles.create!(new_article_attributes)
    render json: present(article)
  rescue KnowledgeBase::PageReader::Error, KnowledgeBase::FileReader::Error => e
    render_could_not_create_error(e.message)
  end

  def update
    @article.update!(article_params)
    render json: present(@article)
  end

  def destroy
    @article.destroy!
    head :ok
  end

  def import
    data = JSON.parse(params.require(:file).read)
    render json: KnowledgeBase::Importer.new(account: Current.account, data: data).perform
  rescue JSON::ParserError
    render_could_not_create_error(I18n.t('knowledge_base.import.not_json'))
  rescue KnowledgeBase::Importer::Error => e
    render_could_not_create_error(e.message)
  end

  def refresh
    page = KnowledgeBase::PageReader.new(url: @article.source_url).perform
    @article.update!(content: page[:content])
    render json: present(@article)
  rescue KnowledgeBase::PageReader::Error => e
    render_could_not_create_error(e.message)
  end

  private

  def article_params
    params.require(:knowledge_article).permit(*FIELDS)
  end

  def fetch_article
    @article = Current.account.knowledge_articles.find(params[:id])
  end

  def new_article_attributes
    case params[:source]
    when 'url' then page_attributes
    when 'file' then file_attributes
    else article_params.merge(source: 'text')
    end
  end

  def page_attributes
    url = params.require(:url).to_s.strip
    page = KnowledgeBase::PageReader.new(url: url).perform
    { title: params[:title].presence || page[:title], content: page[:content], source: 'url', source_url: url }
  end

  # A file comes as upload, or (PDF) as the text the browser read from it
  def file_attributes
    file = params[:file]
    content = file.respond_to?(:read) ? KnowledgeBase::FileReader.new(file: file).perform : params.require(:content)
    name = file.respond_to?(:original_filename) ? file.original_filename : params.require(:file_name)
    { title: params[:title].presence || File.basename(name.to_s, '.*'), content: content, source: 'file', file_name: name }
  end

  def present(article)
    article.slice(:id, :title, :source, :source_url, :file_name, :updated_at, *AGENT_FIELDS)
           .merge(content: article.content, size: article.content.length)
  end
end
