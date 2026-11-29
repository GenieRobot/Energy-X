# Bottom bar content after the status line: slide navigation, dots, reset and the free-play switcher.
class DeckComponent < ApplicationComponent
  SLIDES = [
    { id: "key", title: "Solar for everyone", camera: "close on an apartment block, empty roof highlighted", time_of_day: "evening", window: [ 18, 19.75 ], image: "close", phone: nil },
    { id: "waste", title: "Wasted sun", camera: "pull back over the PV plants, export blocked", time_of_day: "midday", window: [ 11, 13.5 ], image: "close", phone: nil },
    { id: "fund", title: "Crowdfunding", camera: "close on the new site", time_of_day: "afternoon", window: [ 12.5, 16.5 ], image: "close", phone: { app: "home", left: 70 } },
    { id: "night", title: "Pool and delivery", camera: "Nicosia street to Ελένη’s building", time_of_day: "night", window: [ 19.5, 23.5 ], image: "night", phone: { app: "jinius", left: 590 } },
    { id: "ledger", title: "Ledger", camera: "slow orbit of the battery, dimmed", time_of_day: "any", window: nil, image: "day", phone: nil },
    { id: "city", title: "Smart City (bonus)", camera: "low along a Nicosia street, lights switching", time_of_day: "night", window: [ 19.5, 23.5 ], image: "night", phone: nil },
    { id: "grid", title: "Grid resilience (bonus)", camera: "power line near a substation, then wide over the city", time_of_day: "night", window: [ 19.5, 23.5 ], image: "night", phone: nil },
    { id: "biz", title: "Business model", camera: "slow pan over the build-out", time_of_day: "any", window: nil, image: "day", phone: nil },
    { id: "road", title: "Roadmap", camera: "pull back from Cyprus to a globe", time_of_day: "any", window: nil, image: "night", phone: nil },
    { id: "close", title: "The key to Cyprus", camera: "zoom out to the whole island, south-coast build-out", time_of_day: "night", window: [ 20, 23.75 ], image: "night", phone: nil }
  ].freeze

  SWITCHER = [
    { name: "USER", color: "#A9C8F5", buttons: [ [ "phone", "Phone" ], [ "fund", "Project page" ] ] },
    { name: "ADMIN", color: "#DCC8FF", buttons: [ [ "build", "New project" ], [ "pool", "Pool" ], [ "ledger", "Ledger" ] ] },
    { name: "PITCH", color: "#FFD983", buttons: [ [ "biz", "Business" ], [ "city", "Smart City" ], [ "grid", "Blackout" ] ] }
  ].freeze

  def slides = SLIDES

  def slides_json = SLIDES.to_json

  def label = "1 / 10 · #{SLIDES.first[:title]}"
end
