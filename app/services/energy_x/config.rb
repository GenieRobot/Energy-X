module EnergyX
  # Runtime configuration from ENV. `.env.local` (never committed) is read once at boot.
  module Config
    ENV_FILE = ".env.local"
    LINE = /\A(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=(.*)\z/

    module_function

    # Reads KEY=value lines into ENV; existing variables win. A missing file is ignored.
    def load_env_file!(path = Rails.root.join(ENV_FILE))
      return unless File.file?(path)

      File.foreach(path) do |line|
        match = LINE.match(line.strip)
        next unless match

        key, value = match.captures
        value = value.strip
        value = value[1..-2] if value.length >= 2 && value[0] == value[-1] && %w[" '].include?(value[0])
        ENV[key] = value unless ENV.key?(key)
      end
    end

    def fetch(name)
      ENV.fetch(name.to_s)
    end

    # :live only when ENERGY_X_<PROVIDER>_MODE=live, otherwise :simulated.
    def mode(provider)
      ENV["ENERGY_X_#{provider.to_s.upcase}_MODE"] == "live" ? :live : :simulated
    end

    def chain_live?
      ENV["ENERGY_X_CHAIN_MODE"] == "live"
    end
  end
end
