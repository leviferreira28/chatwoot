# "Atualizar pelo modelo": the template's new texts for an agent, section by section (each
# "#" heading of the prompt and the base), against what the agent has now and what the
# template made the last time (its snapshot):
# - same: the agent already has the template's text;
# - auto: only the template changed it, so it updates;
# - mine: only the company changed it, so the agent's text stays;
# - conflict: both changed it (or there is no snapshot yet, as when linking an agent made
#   before templates): the administrator picks, and the agent's text is the default.
# A section the template takes out goes away only when the company had not changed it; a
# section only the agent has stays where it was. Nothing is saved here.
class AiAgents::TemplateMerge
  TEXTS = %w[prompt internal_base handoff_description].freeze
  HEADING = /^(?=\#{1,3} )/

  pattr_initialize [:rendered!, :current!, :snapshot!]

  def perform
    TEXTS.to_h { |field| [field, field == 'handoff_description' ? whole(field) : sections(field)] }
         .merge('tools' => tools)
  end

  private

  def whole(field)
    [entry('', snapshot[field], current[field], rendered[field], base_known: snapshot.key?(field))]
  end

  def sections(field)
    base = split(snapshot[field])
    mine = split(current[field])
    theirs = split(rendered[field])
    entries = theirs.map { |key, text| entry(key, base[key], mine[key], text, base_known: snapshot[field].present?) }
    place_own_sections(entries, mine, theirs, base)
  end

  # A section only the agent has stays after the section it followed, unless the template
  # took it out and the company never changed it
  def place_own_sections(entries, mine, theirs, base)
    previous = nil
    mine.each do |key, text|
      entries.insert(position_after(entries, previous), own_entry(key, text)) if keep_own?(key, text, theirs, base)
      previous = key if entries.any? { |item| item[:key] == key }
    end
    entries
  end

  def keep_own?(key, text, theirs, base)
    !theirs.key?(key) && !(base.key?(key) && same?(base[key], text))
  end

  def position_after(entries, previous)
    previous ? entries.index { |item| item[:key] == previous } + 1 : 0
  end

  def own_entry(key, text)
    { key: key, status: 'mine', mine: text, theirs: '', choice: 'mine' }
  end

  # The default choice: the template's text unless the company's own text is at stake
  def entry(key, base, mine, theirs, base_known:)
    status = status_of(base, mine, theirs, base_known)
    keep_mine = %w[mine conflict].include?(status) && mine.present?
    { key: key, status: status, mine: mine.to_s, theirs: theirs.to_s, choice: keep_mine ? 'mine' : 'theirs' }
  end

  def status_of(base, mine, theirs, base_known)
    return 'same' if same?(mine, theirs)
    return 'conflict' unless base_known
    return 'auto' if same?(mine, base)
    return 'mine' if same?(theirs, base)

    'conflict'
  end

  # { heading line => section text }; the text before the first heading under ""
  def split(text)
    counts = Hash.new(0)
    text.to_s.split(HEADING).to_h do |section|
      title = section.lines.first.to_s.strip
      key = section.start_with?('#') ? title : ''
      counts[key] += 1
      [counts[key] > 1 ? "#{key} (#{counts[key]})" : key, section]
    end
  end

  def same?(one, other)
    normalize(one) == normalize(other)
  end

  def normalize(text)
    text.to_s.gsub(/[ \t]+$/, '').gsub(/\n{2,}/, "\n\n").strip
  end

  # The template's new tools come in and the ones it dropped go out; tools the company added stay
  def tools
    base = Array(snapshot['tools'])
    theirs = Array(rendered['tools'])
    mine = Array(current['tools'])
    return (mine | theirs) if base.empty?

    (mine - (base - theirs)) | (theirs - base)
  end
end
