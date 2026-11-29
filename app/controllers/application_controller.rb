class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # One presenter drives the shared simulation. When ENERGY_X_PRESENTER_KEY is set, only a browser
  # that opened the page with ?key=<that key> may advance, reset, invest or reserve; others watch.
  before_action :remember_presenter
  before_action :require_presenter, unless: -> { request.get? || request.head? }
  helper_method :presenter?

  private

  def presenter_key = ENV["ENERGY_X_PRESENTER_KEY"].to_s

  def remember_presenter
    return if presenter_key.empty? || params[:key].blank?

    cookies.signed.permanent[:presenter] = "1" if ActiveSupport::SecurityUtils.secure_compare(params[:key].to_s, presenter_key)
  end

  def presenter? = presenter_key.empty? || cookies.signed[:presenter] == "1"

  def require_presenter
    head :forbidden unless presenter?
  end
end
