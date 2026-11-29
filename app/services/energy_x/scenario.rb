require "json"

module EnergyX
  Scenario = Struct.new(
    :version, :step_minutes, :start_step, :seed_prerun_steps, :grid_limit_wh_per_step,
    :light_full_wh_per_step, :unit_capacity_wh, :export_window_steps, :prng_seed,
    :gen_wh, :light_req_wh, :price_eur_mwh, :pack_weight,
    keyword_init: true
  ) do

    def self.load
      @load ||= begin
        data = JSON.parse(File.read(File.expand_path("../../../config/energy_x/scenario.json", __dir__)))
        new(**members.to_h { |m| [m, data.fetch(m.to_s)] }.transform_values { |v| deep_freeze(v) }).freeze
      end
    end

    def self.deep_freeze(value)
      value.each { |v| deep_freeze(v) } if value.is_a?(Array)
      value.freeze
    end
  end
end
