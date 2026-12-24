# The page a customer opens from the signing link (/assinar#<token>): a small Vue app
# (entrypoints/signature.js) that talks to Public::Api::V1::KzSignaturesController.
class KzSignaturePagesController < ApplicationController
  def show
    @global_config = GlobalConfig.get('LOGO_THUMBNAIL', 'BRAND_NAME', 'INSTALLATION_NAME')
    render layout: false
  end
end
