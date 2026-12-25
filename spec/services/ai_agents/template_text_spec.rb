require 'rails_helper'

RSpec.describe AiAgents::TemplateText do
  let(:text) do
    "Oferecemos [[tv]] e internet.\n[[#tv]]\n## TV\nApp [[tv]][[#tv_parceira]] e [[tv_parceira]][[/tv_parceira]].\n[[/tv]]\n" \
      "[[^tv]]\nSem TV.\n[[/tv]]\nFim."
  end

  it 'keeps the blocks of the products offered and puts their names in' do
    filled = described_class.new(text, { 'tv' => 'MinhaTV', 'tv_parceira' => '' }).perform

    expect(filled).to eq("Oferecemos MinhaTV e internet.\n## TV\nApp MinhaTV.\nFim.")
  end

  it 'takes out the parts of a product turned off and keeps its fallback' do
    filled = described_class.new(text, { 'tv' => '', 'tv_parceira' => '' }).perform

    expect(filled).to eq("Oferecemos  e internet.\nSem TV.\nFim.")
    expect(filled).not_to include('[[')
  end
end
