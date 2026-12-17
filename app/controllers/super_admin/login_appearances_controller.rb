# The installation's sign-in page and app icon (Super Admin › Configurações › Tela de login)
class SuperAdmin::LoginAppearancesController < SuperAdmin::ApplicationController
  FILES = %i[side_media mascot_image app_icon].freeze

  before_action :fetch_login_appearance

  def show; end

  def update
    FILES.each { |file| @login_appearance.public_send(file).purge_later if params.dig(:login_appearance, :"remove_#{file}") == '1' }

    if @login_appearance.update(login_appearance_params)
      redirect_to super_admin_login_appearance_path, notice: I18n.t('super_admin.login_appearance.saved')
    else
      flash.now[:alert] = @login_appearance.errors.full_messages.to_sentence
      render :show, status: :unprocessable_entity
    end
  end

  private

  def fetch_login_appearance
    @login_appearance = LoginAppearance.current
  end

  def login_appearance_params
    params.require(:login_appearance).permit(:style, :title_start, :title_brand, :title_end, :subtitle, :mascot_color, :show_mascot, *FILES)
  end
end
