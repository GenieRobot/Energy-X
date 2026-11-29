# Run endpoints of the web contract. Every action responds with the live panel streams.
class RunsController < ApplicationController
  MAX_STEPS = 16
  FUND_SLIDE = 3

  def advance
    EnergyX::Funding.ensure_demo_project! if params[:slide].to_i >= FUND_SLIDE
    result = EnergyX::Advance.call(steps: params[:steps].to_i.clamp(0, MAX_STEPS), expected_index: params.require(:expected_index).to_i)
    if result == :ok
      ActiveSupport::Notifications.instrument("energy_x.beat_committed", step_index: run.step_index)
      EnergyX::Providers::Nokia.latest
      EnergyX::Providers::OpenMeteo.latest
    end
    render_streams(result == :stale ? :conflict : :ok)
  end

  def reset
    EnergyX::Seed.call
    render_streams
  end

  def blackout
    # Lock and reload: a stale copy would write an old engine state over a beat committed meanwhile.
    Run.transaction { EnergyX::Blackout.trigger!(run.lock!) }
    render_streams
  end

  def finish_funding
    EnergyX::Funding.finish!(run:)
    render_streams
  end

  private

  def run
    @run ||= Run.find_by!(slug: "demo")
  end

  def render_streams(status = :ok)
    snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
    render partial: "runs/streams", formats: :turbo_stream, locals: { snapshot: }, status:
  end
end
