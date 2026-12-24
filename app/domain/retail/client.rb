# frozen_string_literal: true

require "net/http"

class Retail::Client
  class Failure < StandardError; end

  MAX_BYTES = 4.megabytes
  RATE_LOCK = Mutex.new

  def initialize(provider)
    @provider = provider
  end

  def get(url, remaining: 3)
    raise Failure unless @provider.allowed?(url) && remaining.positive?

    uri = URI(url)
    response, body = request(uri)
    case response
    when Net::HTTPSuccess then Nokogiri::HTML(body, nil, "UTF-8")
    when Net::HTTPRedirection then get(uri.merge(response.fetch("location")).to_s, remaining: remaining - 1)
    else raise Failure
    end
  rescue URI::Error, KeyError, Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError, Net::ProtocolError
    raise Failure
  end

  private

  def request(uri)
    http = Net::HTTP.new(uri.host, 443, nil)
    http.use_ssl = true
    http.max_retries = 0
    http.open_timeout = 4
    http.read_timeout = 6
    body = +"".b
    RATE_LOCK.synchronize { sleep 1 }
    Timeout.timeout(15) do
      response = http.get(uri.request_uri, "User-Agent" => "NutriCalc/1.0", "Accept-Encoding" => "identity") do |chunk|
        raise Failure if body.bytesize + chunk.bytesize > MAX_BYTES

        body << chunk
      end
      [ response, body ]
    end
  end
end
