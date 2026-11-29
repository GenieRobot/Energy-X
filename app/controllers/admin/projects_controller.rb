module Admin
  class ProjectsController < ApplicationController
    def create
      category = params[:category].to_s
      capacity_mwh = Integer(params[:capacity_mwh].to_s, exception: false)
      site = params[:site].to_s
      return head :unprocessable_entity unless valid?(category, capacity_mwh, site)

      EnergyX::Funding.create_project!(category: category, capacity_wh: capacity_mwh * 1_000_000, site: site)
      @snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
      render formats: :turbo_stream
    end

    private

    def valid?(category, capacity_mwh, site)
      NewProjectComponent::CAPACITIES_MWH.include?(capacity_mwh) &&
        NewProjectComponent::SITES.fetch(category, []).include?(site)
    end
  end
end
