# == Schema Information
#
# Table name: account_appearances
#
#  id                 :bigint           not null, primary key
#  app_name           :string
#  home_layout        :jsonb            not null
#  mascot_color       :string
#  primary_color_dark :string
#  primary_color      :string
#  sidebar_background :string
#  sidebar_text       :string
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  account_id         :bigint           not null
#
# Indexes
#
#  index_account_appearances_on_account_id  (account_id) UNIQUE
#

# How the dashboard looks for one account (tenant): name, logos, favicon and colors.
# Blank values fall back to the installation's own branding.
class AccountAppearance < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'appearance', label: ->(_record) { 'Aparência' }

  include Rails.application.routes.url_helpers
  include AccountAppearanceHomeLayout

  IMAGES = %i[logo logo_dark favicon mascot_image announcement_image].freeze
  ALLOWED_IMAGE_TYPES = %w[image/png image/jpeg image/webp].freeze
  MAX_IMAGE_SIZE = 3.megabytes
  HEX_COLOR = /\A#\h{6}\z/

  belongs_to :account
  IMAGES.each { |image| has_one_attached image }

  validates :account_id, uniqueness: true
  validates :app_name, length: { maximum: 60 }
  validates :primary_color, :primary_color_dark, :sidebar_background, :sidebar_text, :mascot_color,
            format: { with: HEX_COLOR }, allow_blank: true
  validate :acceptable_images

  # Served by the app itself (proxy), so the browser can draw the unread counter over the
  # favicon: an image redirected to the storage host can't be read back from a canvas
  def image_url(image)
    attachment = public_send(image)
    attachment.attached? ? rails_storage_proxy_path(attachment) : nil
  end

  private

  def acceptable_images
    IMAGES.each do |image|
      attachment = public_send(image)
      next unless attachment.attached? && attachment.changed?

      errors.add(image, I18n.t('account_appearance.errors.image_too_big')) if attachment.byte_size > MAX_IMAGE_SIZE
      errors.add(image, I18n.t('account_appearance.errors.image_type')) unless ALLOWED_IMAGE_TYPES.include?(attachment.content_type)
    end
  end
end
