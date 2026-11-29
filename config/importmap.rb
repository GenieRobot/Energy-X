# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# Live 3D island (opt-in, ?twin=3d or ENERGY_X_TWIN=3d); loaded on demand by the twin controller, never preloaded.
pin "three", to: "twin/three.module.min.js", preload: false
pin "twin/scene", to: "twin/scene.js", preload: false
