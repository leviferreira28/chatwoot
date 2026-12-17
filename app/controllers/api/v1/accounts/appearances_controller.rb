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
    permitted = params.permit(:app_name, :primary_color, :primary_color_dark, :sidebar_background, :sidebar_text,
                              :mascot_color, *AccountAppearance::IMAGES)
    permitted[:home_layout] = parsed_home_layout if params.key?(:home_layout)
    permitted
  end

  # The home page layout comes as JSON next to the image files (multipart); the model checks its shape
  def parsed_home_layout
    JSON.parse(params[:home_layout].to_s)
  rescue JSON::ParserError
    params[:home_layout].to_s
  end

  def remove_images
    AccountAppearance::IMAGES.each do |image|
      @appearance.public_send(image).purge_later if ActiveModel::Type::Boolean.new.cast(params[:"remove_#{image}"])
    end
  end
end
