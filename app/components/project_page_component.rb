class ProjectPageComponent < ApplicationComponent
  FEED_COLORS = {
    "you" => "#FFD27A",
    "citizen" => "#7FE3DD",
    "company" => "#A9C8F5",
    "institution" => "#FFD983"
  }.freeze

  def initialize(snapshot:)
    @project = snapshot.dig("project")
    @boc = snapshot.dig("api", "boc")
  end

  private

  def status_text
    case @project["status"]
    when "none" then "Create a project in the admin view first"
    when "live" then "Funded · ERC-1155 tokens minted · asset live"
    when "funding"
      if @project["seeded"]
        "Funding · money held in custody at Bank of Cyprus until the goal is met"
      else
        "Open · waiting for the first investor"
      end
    end
  end

  def status_color
    @project["status"] == "live" ? "#7FE3DD" : "#FFD983"
  end

  def meta_text
    "Category #{@project["category"]} · #{@project["capacity_wh"] / 1_000_000} MWh · #{@project["site"]} · 1 token = €1"
  end

  def response_text
    return "no request yet · waiting for the first payment from the phone" if @boc.nil?
    return "#{@boc["status"]} · #{@boc["error"]}" unless @boc["status"] == "completed"

    euros = delimit(@boc["amount_cents"] / 100)
    text = "#{@boc["http_status"]} Created · payment #{@boc["reference"]} · €#{euros}.00"
    if @project["status"] == "live"
      "#{text} · confirmed · #{euros} tokens minted"
    else
      "#{text} · held in custody until funded"
    end
  end

  def response_color
    return "#C6D3DC" if @boc.nil?
    @boc["status"] == "completed" ? "#7FE3DD" : "#FFB59E"
  end
end
