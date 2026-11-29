# Open-Meteo · real weather in Nicosia

## What is called

`GET https://api.open-meteo.com/v1/forecast?latitude=35.1856&longitude=33.3823&current=temperature_2m,cloud_cover,shortwave_radiation,is_day&timezone=UTC`. No API key, no account. Host allowlist `api.open-meteo.com`, timeouts 3 s connect and 8 s read, no redirects (`EnergyX::Providers::OpenMeteo.latest`).

## When

After each committed beat `RunsController#advance` calls `OpenMeteo.latest`, outside any transaction. The operation's event key is the 10-minute bucket (`latest-<unix time / 600>`), so at most one HTTP request per 10 minutes is made; other calls return the stored row. It never raises: a failure or timeout is stored in `provider_operations` (provider `open_meteo`) and the slide shows "weather unavailable".

## Mode

Live by default because no credentials are needed. `ENERGY_X_OPEN_METEO_MODE=simulated` switches it off and stores a labelled sample instead. Tests and `energy_x:demo` always run simulated, without network.

## Where it is shown

Slide 2 ("Wasted sun"), one line at the bottom of the live box: `Real weather, not the model · Nicosia now · 612 W/m² solar irradiance · 24 °C · 10 % cloud · LIVE SANDBOX · Weather data by Open-Meteo.com`, or `Nicosia now · weather unavailable`. The snapshot carries it as `api.open_meteo` (integers, read from the newest stored operation; the read model makes no request).

## Licence and attribution

Open-Meteo data is licensed CC BY 4.0. Attribution required: "Weather data by Open-Meteo.com". The free API is for non-commercial use; this is a hackathon demo.

## What it is and is not used for

It is a real, third-party, display-only reading of the weather now. It is NOT fed into the simulation: the solar curve on the slide and everywhere else is modelled from the scenario, and the slide says so. Changing or losing the reading changes nothing else.
