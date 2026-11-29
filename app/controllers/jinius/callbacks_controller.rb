module Jinius
  # Receives whatever Jinius sends. Stores it verbatim and always answers 200.
  class CallbacksController < ActionController::Base
    skip_forgery_protection

    def create
      callback = JiniusCallback.from_request(request)
      callback.save!
      note_in_audit(callback)
      return head(:ok) if request.head?
      return render(plain: "ok") if request.get?

      render json: { received: true, id: callback.id }
    rescue StandardError => e
      Rails.logger.error("jinius callback not stored: #{e.class}: #{e.message}")
      request.get? || request.head? ? render(plain: "ok") : render(json: { received: false })
    end

    def log
      @callbacks = JiniusCallback.newest.limit(50)
      respond_to do |format|
        format.html { render layout: false }
        format.json { render json: @callbacks.map(&:as_log_json) }
      end
    end

    private

    # Visible in the demo's audit chain. Never allowed to fail the callback.
    def note_in_audit(callback)
      run = Run.find_by(slug: "demo") or return
      EnergyX::Audit.record(kind: "Callback", step: run.step_index,
                            text: "Jinius callback #{callback.http_method} · #{callback.body.to_s.bytesize} bytes")
    rescue StandardError => e
      Rails.logger.warn("jinius callback audit skipped: #{e.message}")
    end
  end
end
