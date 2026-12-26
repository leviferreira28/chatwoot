require 'rails_helper'

RSpec.describe AiAgents::TemplateMerge do
  let(:snapshot) do
    { 'prompt' => "Intro\n\n## 1 Saudação\nvelho\n\n## 2 Lojas\nlojas\n\n## 3 Planos\nplanos\n", 'internal_base' => '',
      'handoff_description' => 'Transferir', 'tools' => %w[a b] }
  end
  let(:current) do
    { 'prompt' => "Intro\n\n## 1 Saudação\nvelho\n\n## 2 Lojas\nminhas lojas\n\n## Extra\nminha regra\n\n## 3 Planos\nmeus planos\n",
      'internal_base' => '', 'handoff_description' => 'Transferir', 'tools' => %w[a x] }
  end
  let(:rendered) do
    { 'prompt' => "Intro\n\n## 1 Saudação\nnovo\n\n## 2 Lojas\nlojas\n\n## 3 Planos\nplanos novos\n\n## 4 Nova\nnova\n",
      'internal_base' => '', 'handoff_description' => 'Transferir quando', 'tools' => %w[a b c] }
  end

  def statuses(merge)
    merge['prompt'].map { |entry| entry.values_at(:key, :status, :choice) }
  end

  it 'updates what only the template changed, keeps the company edits and asks where both changed' do
    merge = described_class.new(rendered: rendered, current: current, snapshot: snapshot).perform

    expect(statuses(merge)).to eq([['', 'same', 'theirs'], ['## 1 Saudação', 'auto', 'theirs'], ['## 2 Lojas', 'mine', 'mine'],
                                   ['## Extra', 'mine', 'mine'], ['## 3 Planos', 'conflict', 'mine'], ['## 4 Nova', 'auto', 'theirs']])
    expect(merge['handoff_description'].first).to include(status: 'auto', theirs: 'Transferir quando')
    expect(merge['tools']).to eq(%w[a x c])
  end

  it 'asks about every different section when the agent has no snapshot yet' do
    merge = described_class.new(rendered: rendered, current: current, snapshot: {}).perform

    expect(statuses(merge).map(&:second)).to eq(%w[same conflict conflict mine conflict conflict])
    expect(statuses(merge).last).to eq(['## 4 Nova', 'conflict', 'theirs'])
    expect(merge['tools']).to eq(%w[a x b c])
  end
end
