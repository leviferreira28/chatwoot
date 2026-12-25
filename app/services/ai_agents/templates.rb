# The ready-made agents of the Agents screen (Novo agente › Usar um modelo): one per role, from
# the KzNet service, with the company and the agent names as variables. Each lives in
# config/agent_templates/agents/<role> as meta.yml (name, role, when to hand over, tools, the
# products the company may offer and the other company data asked when creating), prompt.md
# and base.md. The products and data are filled in when the agent is created
# (AiAgents::TemplateValues, AiAgents::TemplateText); left as they came, they keep the
# template's default.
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
    AiAgents::TemplateValues.new(template, {}).text
  end

  def fill(text, values)
    AiAgents::TemplateText.new(text, values).perform
  end

  # The agent as the company's data make it: products off take their parts and tools out
  def render(key, typed)
    template = find(key)
    return if template.nil?

    values = AiAgents::TemplateValues.new(template, typed.to_h.stringify_keys)
    text = values.text
    { template_key: template[:key], template_values: values.stored, name: template[:name], role: template[:role],
      handoff_description: fill(template[:handoff_description], text), tools: tools_for(template, text),
      prompt: fill(template[:prompt], text), internal_base: fill(template[:internal_base], text) }
  end

  def tools_for(template, values)
    removed = template[:product_tools].select { |product, _tools| values[product].blank? }.values.flatten
    template[:tools] - removed
  end
end
