# The name the AI agents may call the customer by: the first name of a person, cleaned, from
# the WhatsApp contact or the customer's record. Follows the KzNet name rule: emojis and
# symbols go away; a profile with no name pattern (all lowercase, digits, repeated letters),
# a generic word, a profession or title, a company, a relational or religious nickname or a
# sacred name gives no name at all, so the agent uses a neutral greeting. "Maria de Jesus"
# is still Maria: only a name that starts with a sacred word is refused.
class AiAgents::ContactName
  MIN_LENGTH = 2
  GENERIC = %w[cliente usuario usuário user contato whatsapp wpp zap teste test admin suporte atendimento].freeze
  PROFESSIONS = %w[
    barbeiro barbeira mecanico mecânico doutor doutora dr dra sr sra senhor senhora vendedor vendedora pastor pastora
    professor professora prof motorista pedreiro eletricista advogado advogada enfermeiro enfermeira tecnico técnico
    engenheiro engenheira corretor corretora cabeleireiro cabeleireira manicure diarista padre missionario missionária
  ].freeze
  COMPANY = %w[ltda me eireli mei cnpj cursos curso loja lojas comercio comércio distribuidora servicos serviços store oficial
               empresa grupo construtora mercado mercadinho farmacia farmácia auto pecas peças informatica informática].freeze
  NICKNAMES = %w[mamae mamãe mae mãe papai pai vovo vovó vovô abencoado abençoado abencoada abençoada guerreiro guerreira
                 servo serva filho filha amor bebe bebê princesa principe príncipe].freeze
  SACRED = %w[jesus cristo deus anjo são sao santo santa espirito espírito].freeze
  SACRED_PHRASES = ['virgem maria', 'nossa senhora', 'espirito santo', 'espírito santo'].freeze

  # The first name, or nil when the rule refuses it
  def self.first_name(raw)
    new(raw).first_name
  end

  def initialize(raw)
    @text = raw.to_s.gsub(/[^\p{L}\s'-]/, ' ').squish
  end

  def first_name
    return if refused?

    @text.split.first.downcase.split('-').map(&:capitalize).join('-')
  end

  private

  def refused?
    words = @text.downcase.split
    return true if words.empty? || no_name_pattern?

    first = words.first
    first.length < MIN_LENGTH || refused_word?(words, first) || sacred_start?(words.join(' '), first)
  end

  # A pasted string all in lowercase, or a letter repeated over and over
  def no_name_pattern?
    @text == @text.downcase || @text.match?(/(\p{L})\1{2,}/i)
  end

  def refused_word?(words, first)
    GENERIC.include?(first) || PROFESSIONS.include?(first) || NICKNAMES.include?(first) || words.intersect?(COMPANY)
  end

  def sacred_start?(phrase, first)
    SACRED.include?(first) || SACRED_PHRASES.any? { |sacred| phrase.start_with?(sacred) }
  end
end
