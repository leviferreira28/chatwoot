# The company's data for one template, as typed in Novo agente › Dados da empresa. A product
# turned off (false or blank) stays blank, and so does a product whose required one is off. A
# field left blank, and anything not sent, keeps the template's default. Fields are text, a
# list (rows of columns), or an option (on or off). #stored is what the agent keeps to update
# from the template later; #text also gives each list as text for the prompt.
class AiAgents::TemplateValues
  pattr_initialize :template, :typed

  def stored
    @stored ||= products.merge(template[:fields].to_h { |field| [field['key'], field_value(field)] })
  end

  def text
    lists = template[:fields].select { |field| field['type'] == 'list' }
    stored.merge(lists.map { |field| list_text(field, stored[field['key']]) }.reduce({}, :merge))
  end

  private

  def products
    values = template[:products].to_h { |item| [item['key'], product_value(item)] }
    # A product that only makes sense with another one (the partner TV app needs the TV service)
    template[:products].each { |item| values[item['key']] = '' if item['requires'] && values[item['requires']].blank? }
    values
  end

  def product_value(item)
    return item['default'].to_s unless typed.key?(item['key'])
    return '' if typed[item['key']] == false

    typed[item['key']].to_s.strip
  end

  def field_value(field)
    case field['type']
    when 'list' then list_value(field)
    when 'option' then option_value(field)
    else typed[field['key']].to_s.strip.presence || field['default'].to_s
    end
  end

  def option_value(field)
    on = typed.key?(field['key']) ? ActiveModel::Type::Boolean.new.cast(typed[field['key']]) : field['default']
    on ? 'sim' : ''
  end

  # The rows with the first column filled, each with only the template's columns
  def list_value(field)
    keys = field['columns'].pluck('key')
    rows = Array(typed[field['key']]).filter_map do |row|
      clean = keys.index_with { |key| row.to_h.stringify_keys[key].to_s.strip }
      clean if clean[keys.first].present?
    end
    rows.presence || field['default']
  end

  # "Serrinha ou Teofilândia", in bold, the first one, and as the rows of a table
  def list_text(field, rows)
    key = field['key']
    names = rows.pluck(field['columns'].first['key'])
    { "#{key}_nomes" => joined(names), "#{key}_negrito" => joined(names.map { |name| "**#{name}**" }),
      "#{key}_primeira" => names.first.to_s, "#{key}_tabela" => rows.map { |row| table_row(field, row) }.join("\n") }
  end

  def joined(names)
    names.size > 1 ? "#{names[0..-2].join(', ')} ou #{names.last}" : names.first.to_s
  end

  def table_row(field, row)
    cells = field['columns'].map { |column| column['code'] ? "`#{row[column['key']]}`" : row[column['key']] }
    "| #{cells.join(' | ')} |"
  end
end
