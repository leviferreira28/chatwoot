# == Schema Information
#
# Table name: login_appearances
#
#  id           :bigint           not null, primary key
#  mascot_color :string
#  show_mascot  :boolean          default(TRUE), not null
#  style        :string           default("split"), not null
#  subtitle     :string
#  title_brand  :string
#  title_end    :string
#  title_start  :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#

# The sign-in page of the whole installation (it shows before anyone picks an account) and
# the icon of the installed app, set in Super Admin › Configurações › Tela de login. Blank
# texts keep the KzChat defaults. One row; LoginAppearance.public_payload goes to the page.
class LoginAppearance < ApplicationRecord
  include Rails.application.routes.url_helpers

  STYLES = %w[split centered].freeze
  IMAGE_TYPES = %w[image/png image/jpeg image/webp].freeze
  VIDEO_TYPES = %w[video/mp4 video/webm].freeze
  MAX_IMAGE_SIZE = 3.megabytes
  MAX_VIDEO_SIZE = 8.megabytes
  TEXT_LIMITS = { title_start: 60, title_brand: 40, title_end: 60, subtitle: 200 }.freeze
  HEX_COLOR = /\A#\h{6}\z/

  has_one_attached :side_media
  has_one_attached :mascot_image
  has_one_attached :app_icon

  validates :style, inclusion: { in: STYLES }
  validates :mascot_color, format: { with: HEX_COLOR }, allow_blank: true
  TEXT_LIMITS.each { |field, limit| validates field, length: { maximum: limit } }
  validate :acceptable_files

  def self.current
    first || new
  end

  # What the sign-in page reads (window.globalConfig.KZ_LOGIN); nothing secret
  def self.public_payload
    current.public_payload
  end

  def public_payload
    {
      style: style, title_start: title_start, title_brand: title_brand, title_end: title_end, subtitle: subtitle,
      mascot_color: mascot_color, show_mascot: show_mascot, side_media_url: file_url(side_media),
      side_media_video: side_media.attached? && VIDEO_TYPES.include?(side_media.content_type),
      mascot_image_url: file_url(mascot_image), app_icon_url: file_url(app_icon)
    }
  end

  # Only files already stored have an address: a file refused by the validations has none yet
  def file_url(attachment)
    attachment.attached? && attachment.blob.persisted? ? rails_storage_proxy_path(attachment) : nil
  end

  private

  def acceptable_files
    check_file(:mascot_image, IMAGE_TYPES, MAX_IMAGE_SIZE)
    check_file(:app_icon, %w[image/png], MAX_IMAGE_SIZE)
    check_file(:side_media, IMAGE_TYPES + VIDEO_TYPES, side_media_limit)
  end

  def side_media_limit
    side_media.attached? && VIDEO_TYPES.include?(side_media.content_type) ? MAX_VIDEO_SIZE : MAX_IMAGE_SIZE
  end

  def check_file(name, types, limit)
    attachment = public_send(name)
    return unless attachment.attached? && attachment.changed?

    errors.add(name, I18n.t('login_appearance.errors.file_type')) unless types.include?(attachment.content_type)
    errors.add(name, I18n.t('login_appearance.errors.file_too_big', size: limit / 1.megabyte)) if attachment.byte_size > limit
  end
end
