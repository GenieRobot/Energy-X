# The demo page (web contract, page structure). Renders from the snapshot only.
class DemoController < ApplicationController
  TWIN_IMAGES = { "day" => "twin/day.jpg", "close" => "twin/close.jpg", "night" => "twin/night.jpg" }.freeze

  helper_method :twin_images, :jinius_event_keys

  def show
    @snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
  end

  private

  # Only the images present in the asset load path; #twin shows its solid background otherwise.
  def twin_images
    TWIN_IMAGES.select { |_, path| Rails.application.assets.load_path.find(path) }
  end

  # One fresh idempotency key per offer and page render.
  def jinius_event_keys
    Phone::JiniusScreenComponent::OFFERS.to_h { |offer| [ offer[:id], SecureRandom.hex(8) ] }
  end
end
