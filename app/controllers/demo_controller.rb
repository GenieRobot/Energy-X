# The demo page (web contract, page structure). Renders from the snapshot only.
class DemoController < ApplicationController
  TWIN_IMAGES = { "day" => "twin/day.jpg", "close" => "twin/close.jpg", "night" => "twin/night.jpg" }.freeze

  helper_method :twin_images, :twin_3d?, :jinius_event_keys

  def show
    @snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
  end

  private

  # Only the images present in the asset load path; #twin shows its solid background otherwise.
  def twin_images
    TWIN_IMAGES.select { |_, path| Rails.application.assets.load_path.find(path) }
  end

  # The live 3D island is opt-in: ?twin=3d or ENERGY_X_TWIN=3d; the images stay otherwise.
  def twin_3d?
    params[:twin] == "3d" || ENV["ENERGY_X_TWIN"] == "3d"
  end

  # One fresh idempotency key per offer and page render.
  def jinius_event_keys
    Phone::JiniusScreenComponent::OFFERS.to_h { |offer| [ offer[:id], SecureRandom.hex(8) ] }
  end
end
