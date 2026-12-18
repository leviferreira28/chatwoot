require 'rails_helper'

RSpec.describe 'Super Admin sign-in page settings', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:icon) { fixture_file_upload(Rails.root.join('spec/assets/avatar.png'), 'image/png') }

  before { sign_in(super_admin, scope: :super_admin) }

  it 'saves the texts, style and app icon, and the sign-in page and manifest pick them up' do
    get '/super_admin/login_appearance'
    expect(response).to have_http_status(:ok)

    patch '/super_admin/login_appearance', params: {
      login_appearance: { style: 'centered', title_brand: 'Provedor X', subtitle: 'Atendimento rápido', show_mascot: '0', app_icon: icon }
    }
    expect(response).to redirect_to('/super_admin/login_appearance')
    expect(LoginAppearance.current).to have_attributes(style: 'centered', title_brand: 'Provedor X', show_mascot: false)

    get '/app/login'
    expect(response.body).to include('Provedor X')

    get '/kz_manifest'
    expect(response.parsed_body['icons'].first['src']).to start_with('/rails/active_storage/blobs/proxy/')
  end

  it 'refuses an unknown style or a mascot color that is not a color' do
    patch '/super_admin/login_appearance', params: { login_appearance: { style: 'neon', mascot_color: 'green' } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(LoginAppearance.count).to eq(0)
  end

  it 'shows the error for a refused file instead of failing' do
    text = fixture_file_upload(Rails.root.join('spec/assets/sample.pdf'), 'application/pdf')

    patch '/super_admin/login_appearance', params: { login_appearance: { mascot_image: text } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(LoginAppearance.current.mascot_image).not_to be_attached
  end

  it 'removes a saved file' do
    LoginAppearance.create!.app_icon.attach(icon)

    patch '/super_admin/login_appearance', params: { login_appearance: { title_start: 'Olá', remove_app_icon: '1' } }

    expect(LoginAppearance.current.reload.app_icon).not_to be_attached
  end
end
