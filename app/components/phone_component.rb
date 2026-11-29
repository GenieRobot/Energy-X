class PhoneComponent < ApplicationComponent
  LAYER_COUNT = 24

  def layers
    Array.new(LAYER_COUNT) do |i|
      { z: "#{format('%.1f', -(i + 1) * 2.2)}px", color: i == LAYER_COUNT - 1 ? "#0A1016" : "#22323E" }
    end
  end
end
