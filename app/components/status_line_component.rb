# The bottom-bar ledger line: the latest ledger event of the snapshot.
class StatusLineComponent < ApplicationComponent
  def initialize(snapshot:)
    @snapshot = snapshot
  end

  def last_event = @snapshot["last_event"]
end
