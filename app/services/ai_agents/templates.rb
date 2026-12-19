# The ready-made agents of the Agents screen ("Modelos prontos"): one per role, from the
# KzNet service, with the company and the agent names as variables and the parts each
# company must review marked «TROCAR: ...». Each lives in config/agent_templates/agents/<role>
# as meta.yml (name, role, when to hand over, tools), prompt.md and base.md.
module AiAgents::Templates
  DIRECTORY = Rails.root.join('config/agent_templates/agents')

  module_function

  def all
    DIRECTORY.children.select(&:directory?).sort.map { |folder| load_template(folder) }
  end

  def load_template(folder)
    meta = YAML.safe_load_file(folder.join('meta.yml'))
    {
      key: folder.basename.to_s, name: meta['name'], role: meta['role'], handoff_description: meta['handoff_description'],
      tools: meta['tools'] & AgentTools::Registry.names, prompt: folder.join('prompt.md').read, internal_base: folder.join('base.md').read
    }
  end
end
