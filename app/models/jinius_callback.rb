# One raw request received on the Jinius callback URL, stored as it arrived.
class JiniusCallback < ApplicationRecord
  BODY_LIMIT = 1_048_576
  HEADER_HINTS = %w[signature secret key event jinius authorization].freeze
  REDACT_HINTS = %w[authorization secret key].freeze

  scope :newest, -> { order(received_at: :desc, id: :desc) }

  # Builds (does not save) a row from a Rack request.
  def self.from_request(request)
    request.body.rewind if request.body.respond_to?(:rewind)
    raw = request.body.read(BODY_LIMIT + 1).to_s
    request.body.rewind if request.body.respond_to?(:rewind)
    truncated = raw.bytesize > BODY_LIMIT
    raw = raw.byteslice(0, BODY_LIMIT) if truncated
    body = raw.dup.force_encoding(Encoding::UTF_8).scrub("?").delete("\u0000")
    env_headers = request.headers.env.select { |k, v| k.start_with?("HTTP_") && v.is_a?(String) }
                         .transform_keys { |k| k.delete_prefix("HTTP_").split("_").map(&:capitalize).join("-") }
    secret = ENV["JINIUS_CALLBACK_SECRET"].presence
    new(
      received_at: Time.current, http_method: request.request_method, content_type: request.content_type,
      headers: filter_headers(env_headers), query: request.query_parameters, body: body,
      parsed: parse(body), remote_ip: request.remote_ip, truncated: truncated,
      secret_seen: secret ? [ *env_headers.values, request.query_string, body ].any? { |v| v.to_s.include?(secret) } : false
    )
  end

  def self.filter_headers(headers)
    headers.each_with_object({}) do |(name, value), out|
      down = name.downcase
      next unless down.start_with?("x-") || HEADER_HINTS.any? { |h| down.include?(h) }
      out[name] = REDACT_HINTS.any? { |h| down.include?(h) } ? "#{value[0, 6]}… (#{value.length})" : value
    end
  end

  def self.parse(body)
    JSON.parse(body)
  rescue JSON::ParserError
    nil
  end

  def pretty_body
    parsed.nil? ? body : JSON.pretty_generate(parsed)
  rescue StandardError
    body
  end

  def as_log_json
    slice(:id, :received_at, :http_method, :content_type, :headers, :query, :body, :parsed, :remote_ip, :truncated, :secret_seen)
  end
end
