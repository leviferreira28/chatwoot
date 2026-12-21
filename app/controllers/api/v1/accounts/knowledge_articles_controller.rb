# "Base de conhecimento" (administrators): what the agent's assistant answers from. An
# article is typed, read from a file (TXT, DOCX; a PDF's text comes read by the browser)
# or from a web page, which "refresh" reads again. Each article also says how the AI agents
# use it (always in the prompt, by consulta, or only the team's assistant) and which agents
# read it; "import" brings the base exported from the old n8n table. A whole site is read in
# the background (KnowledgeBase::SiteCrawler), and refreshing one of its pages reads it all again.
class Api::V1::Accounts::KnowledgeArticlesController < Api::V1::Accounts::BaseController
  LIST_LIMIT = 500
  # The most items removed at once (a whole site read has up to 300 pages)
  BULK_LIMIT = 500
  FIELDS = [:title, :content, :agent_mode, :category, :group_name, :keywords, :priority, :content_format, :active, { agents: [] }].freeze
  AGENT_FIELDS = %i[agent_mode agents category group_name keywords priority content_format active].freeze
  # What every page read from a site keeps from the form
  SITE_FIELDS = %w[agent_mode agents category keywords priority active].freeze

  before_action :check_admin_authorization?
  before_action :fetch_article, only: [:update, :destroy, :refresh]

  def index
    articles = Current.account.knowledge_articles.order(updated_at: :desc).limit(LIST_LIMIT)
    render json: { payload: articles.map { |article| present(article) } }
  end

  def create
    return crawl_site(params.require(:url).to_s.strip, agent_attributes) if params[:source] == 'site'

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

  # Removes the items selected on the screen (e.g. every page read from a site)
  def bulk_delete
    ids = Array(params.require(:ids)).first(BULK_LIMIT)
    deleted = Current.account.knowledge_articles.where(id: ids).destroy_all.size
    render json: { deleted: deleted }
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
    return crawl_site(site_of(@article), @article.slice(*SITE_FIELDS)) if site_of(@article)

    page = KnowledgeBase::PageReader.new(url: @article.source_url).perform
    @article.update!(content: page[:content])
    render json: present(@article)
  rescue KnowledgeBase::PageReader::Error => e
    render_could_not_create_error(e.message)
  end

  private

  def crawl_site(url, attributes)
    pages = params.fetch(:limit, KnowledgeBase::SiteCrawler::DEFAULT_PAGES).to_i.clamp(1, KnowledgeBase::SiteCrawler::MAX_PAGES)
    return render_could_not_create_error(I18n.t('knowledge_base.errors.site_url')) unless valid_site_url?(url)

    KnowledgeBase::SiteCrawlJob.perform_later(Current.account.id, url, pages, attributes.to_h.slice(*SITE_FIELDS))
    render json: { crawling: true, limit: pages }, status: :accepted
  end

  # The group name keeps the start address, so it has to fit in it
  def valid_site_url?(url)
    url.match?(%r{\Ahttps?://}i) && KnowledgeBase::SiteCrawler.group_for(url).length <= 100
  end

  # The start address of the site the article was read from, if it was
  def site_of(article)
    group = article.group_name.to_s
    group.delete_prefix(KnowledgeBase::SiteCrawler::GROUP_PREFIX) if group.start_with?(KnowledgeBase::SiteCrawler::GROUP_PREFIX)
  end

  def agent_attributes
    params.fetch(:knowledge_article, {}).permit(*FIELDS).to_h.slice(*SITE_FIELDS)
  end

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
    { title: params[:title].presence || page[:title], content: page[:content], source: 'url', source_url: url, **agent_attributes }
  end

  # A file comes as upload, or (PDF) as the text the browser read from it
  def file_attributes
    file = params[:file]
    content = file.respond_to?(:read) ? KnowledgeBase::FileReader.new(file: file).perform : params.require(:content)
    name = file.respond_to?(:original_filename) ? file.original_filename : params.require(:file_name)
    { title: params[:title].presence || File.basename(name.to_s, '.*'), content: content, source: 'file', file_name: name,
      **agent_attributes }
  end

  def present(article)
    article.slice(:id, :title, :source, :source_url, :file_name, :updated_at, *AGENT_FIELDS)
           .merge(content: article.content, size: article.content.length)
  end
end
