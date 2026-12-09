class Api::V1::Accounts::AppearancesController < Api::V1::Accounts::BaseController
  before_action :fetch_appearance
  before_action -> { check_authorization(AccountAppearance) }, only: [:update]

  def show; end

  def update
    remove_images
    @appearance.assign_attributes(appearance_params)
    @appearance.save!
    render :show
  end

  private

  def fetch_appearance
    @appearance = Current.account.appearance || Current.account.build_appearance
  end

  def appearance_params
    params.permit(:app_name, :primary_color, :sidebar_background, :sidebar_text, *AccountAppearance::IMAGES)
  end

  def remove_images
    AccountAppearance::IMAGES.each do |image|
      @appearance.public_send(image).purge_later if ActiveModel::Type::Boolean.new.cast(params[:"remove_#{image}"])
    end
  end
end
