# The ready-made agents of the Agents screen (Novo agente › Usar um modelo): one per role, from
# the KzNet service, with the company and the agent names as variables and the parts each
# company must review marked «TROCAR: ...». Each lives in config/agent_templates/agents/<role>
# as meta.yml (name, role, when to hand over, tools, the products the company may offer and the
# other company data asked when creating), prompt.md and base.md. The products and data are
# filled in when the agent is created (AiAgents::TemplateText); left as they came, they keep
# the template's default.
module AiAgents::Templates
  DIRECTORY = Rails.root.join('config/agent_templates/agents')

  module_function

  def all
    DIRECTORY.children.select(&:directory?).sort.map { |folder| load_template(folder) }
  end

  def find(key)
    all.find { |template| template[:key] == key.to_s }
  end

  def load_template(folder)
    meta = YAML.safe_load_file(folder.join('meta.yml'))
    {
      key: folder.basename.to_s, name: meta['name'], role: meta['role'], handoff_description: meta['handoff_description'],
      tools: meta['tools'] & AgentTools::Registry.names, product_tools: meta['product_tools'] || {},
      products: Array(meta['products']), fields: Array(meta['fields']),
      prompt: folder.join('prompt.md').read, internal_base: folder.join('base.md').read
    }.then { |template| template.merge(description: fill(template[:handoff_description], defaults(template))) }
  end

  def defaults(template)
    values_for(template, {})
  end

  def fill(text, values)
    AiAgents::TemplateText.new(text, values).perform
  end

  # The agent as the company's data make it: products off take their parts and tools out
  def render(key, typed)
    template = find(key)
    return if template.nil?

    values = values_for(template, typed.to_h.stringify_keys)
    { template_key: template[:key], template_values: values, name: template[:name], role: template[:role],
      handoff_description: fill(template[:handoff_description], values), tools: tools_for(template, values),
      prompt: fill(template[:prompt], values), internal_base: fill(template[:internal_base], values) }
  end

  # Each product and field of the template as typed. A product turned off (false or blank)
  # stays blank; a field left blank, and anything not sent, keeps the template's default.
  def values_for(template, typed)
    products = template[:products].to_h { |item| [item['key'], product_value(item, typed)] }
    # A product that only makes sense with another one (the partner TV app needs the TV service)
    template[:products].each { |item| products[item['key']] = '' if item['requires'] && products[item['requires']].blank? }
    fields = template[:fields].to_h { |item| [item['key'], typed[item['key']].to_s.strip.presence || item['default'].to_s] }
    products.merge(fields)
  end

  def product_value(item, typed)
    return item['default'].to_s unless typed.key?(item['key'])
    return '' if typed[item['key']] == false

    typed[item['key']].to_s.strip
  end

  def tools_for(template, values)
    removed = template[:product_tools].select { |product, _tools| values[product].blank? }.values.flatten
    template[:tools] - removed
  end
end
