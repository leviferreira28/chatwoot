# The home page (Início) as KzNet support sets it in Aparência: which blocks show and in
# which order, the welcome text under the greeting and an announcement for the whole team.
# Stored as { blocks: [{ key, visible }], welcome, announcement: { enabled, title, text,
# link_url, link_label } }; blocks it does not list keep their place at the end.
module AccountAppearanceHomeLayout
  extend ActiveSupport::Concern

  HOME_BLOCKS = %w[greeting announcement daily_message main_cards now recent shortcuts].freeze
  HOME_TEXT_LIMITS = { 'welcome' => 200 }.freeze
  VISIBILITY_VALUES = [true, false].freeze
  ANNOUNCEMENT_LIMITS = { 'title' => 80, 'text' => 600, 'link_url' => 500, 'link_label' => 40 }.freeze

  included do
    validate :acceptable_home_layout
  end

  private

  def acceptable_home_layout
    layout = home_layout || {}
    return errors.add(:home_layout, :invalid) unless layout.is_a?(Hash)

    errors.add(:home_layout, :invalid) unless valid_home_blocks?(layout['blocks']) && valid_home_texts?(layout)
    errors.add(:home_layout, :invalid) unless valid_announcement?(layout['announcement'])
  end

  def valid_home_blocks?(blocks)
    return true if blocks.nil?
    return false unless blocks.is_a?(Array) && blocks.all? { |block| valid_home_block?(block) }

    keys = blocks.pluck('key')
    keys.uniq.size == keys.size
  end

  def valid_home_block?(block)
    block.is_a?(Hash) && HOME_BLOCKS.include?(block['key']) && VISIBILITY_VALUES.include?(block['visible'])
  end

  def valid_home_texts?(layout)
    HOME_TEXT_LIMITS.all? { |field, limit| text_within?(layout[field], limit) }
  end

  def valid_announcement?(announcement)
    return true if announcement.nil?
    return false unless announcement.is_a?(Hash) && [true, false, nil].include?(announcement['enabled'])
    return false unless ANNOUNCEMENT_LIMITS.all? { |field, limit| text_within?(announcement[field], limit) }

    announcement['link_url'].blank? || announcement['link_url'].to_s.match?(%r{\Ahttps?://\S+\z})
  end

  def text_within?(value, limit)
    value.nil? || (value.is_a?(String) && value.length <= limit)
  end
end
