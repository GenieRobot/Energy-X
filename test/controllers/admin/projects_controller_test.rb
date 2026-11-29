require "test_helper"

class Admin::ProjectsControllerTest < ActionDispatch::IntegrationTest
  setup { EnergyX::Seed.call }

  def targets = css_select("turbo-stream").map { |s| s["target"] }

  test "creates EX-02-C with a 200,000,000 cent goal for 10 MWh and focuses it" do
    EnergyX::Funding.ensure_demo_project!
    post "/admin/projects", params: { category: "C", capacity_mwh: 10, site: "Grid node A" }, as: :turbo_stream

    assert_response :success
    project = Project.find_by!(code: "EX-02-C")
    assert_equal 200_000_000, project.goal_cents
    assert_equal 10_000_000, project.capacity_wh
    assert_equal "Grid node A", project.site
    assert_equal project, EnergyX::Funding.focus_project
    assert_equal %w[project-page status-line], targets
  end

  test "rejects a site of the other category" do
    post "/admin/projects", params: { category: "B", capacity_mwh: 5, site: "Grid node A" }, as: :turbo_stream

    assert_response :unprocessable_entity
  end

  test "rejects an unknown capacity" do
    post "/admin/projects", params: { category: "B", capacity_mwh: 7, site: "Next to PV plant 1" }, as: :turbo_stream

    assert_response :unprocessable_entity
  end
end
