module Admin
  # Free-play panel "build": category, capacity and site of a new project. Static; the choices
  # switch with CSS (:has) and the form posts to Admin::ProjectsController.
  class NewProjectComponent < ApplicationComponent
    CATEGORIES = [
      [ "B", "Category B · next to an existing PV plant" ],
      [ "C", "Category C · grid-connected, with control building" ]
    ].freeze
    CAPACITIES_MWH = [ 5, 10, 15, 20 ].freeze
    SITES = {
      "B" => [ "Next to PV plant 1", "Next to PV plant 2", "Next to PV plant 3" ],
      "C" => [ "Grid node A", "Grid node B", "Free site" ]
    }.freeze
    GOAL_EUR_PER_MWH = 200_000

    def categories = CATEGORIES

    def capacities = CAPACITIES_MWH

    def sites = SITES

    def goal(capacity_mwh) = "€#{delimit(capacity_mwh * GOAL_EUR_PER_MWH)}"

    def containers(capacity_mwh) = capacity_mwh / 5

    def preview_label(capacity_mwh)
      count = containers(capacity_mwh)
      "#{count} #{count == 1 ? "container" : "containers"}"
    end
  end
end
