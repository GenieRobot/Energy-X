# Loads .env.local (never committed) into ENV without overriding existing variables,
# once the autoloaders are ready. Tests run without it.
Rails.application.config.after_initialize do
  EnergyX::Config.load_env_file! unless Rails.env.test?
end
