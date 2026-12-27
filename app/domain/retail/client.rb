# frozen_string_literal: true

require "net/http"

class Retail::Client
  class Failure < StandardError; end
  class Blocked < Failure; end
  class Missing < Failure; end

  MAX_BYTES = 4.megabytes
  RATE_LOCK = Mutex.new
  LIMITS = {}
  SESSION_KEY = :nutri_calc_retail_session

  # Only reuse sockets within this job. Jobs on other threads never share them.
  def self.with_session
    previous = Thread.current[SESSION_KEY]
    connections = {}
    Thread.current[SESSION_KEY] = connections
    yield
  ensure
    Thread.current[SESSION_KEY] = previous
    connections.each_value { |http| http.finish if http.started? }
  end

  def initialize(provider)
    @provider = provider
  end

  def get(url, remaining: 3)
    Nokogiri::HTML(download(url, remaining: remaining), nil, "UTF-8")
  end

  def download(url, remaining: 1)
    raise Failure unless @provider.allowed?(url) && remaining.positive?

    uri = URI(url)
    response, body = request(uri)
    case response
    when Net::HTTPForbidden, Net::HTTPTooManyRequests then raise Blocked
    when Net::HTTPNotFound, Net::HTTPGone then raise Missing
    when Net::HTTPSuccess then body
    when Net::HTTPRedirection then download(uri.merge(response.fetch("location")).to_s, remaining: remaining - 1)
    else raise Failure
    end
  rescue URI::Error, KeyError, Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError, Net::ProtocolError
    raise Failure
  end

  private

  def request(uri)
    body = +"".b
    response = with_connection(uri.host) do |http|
      http.get(uri.request_uri, "User-Agent" => "NutriCalc/1.0", "Accept-Encoding" => "identity") do |chunk|
        raise Failure if body.bytesize + chunk.bytesize > MAX_BYTES

        body << chunk
      end
    end
    [ response, body ]
  end

  def with_connection(host)
    connections = Thread.current[SESSION_KEY]
    http = connections&.fetch(host, nil) || build_connection(host)
    Timeout.timeout(20) do
      if connections && !http.started?
        http.start
        connections[host] = http
      end
      pace(host)
      yield http
    end
  rescue StandardError
    connections&.delete(host)
    http.finish if http && http.started?
    raise
  end

  def build_connection(host)
    Net::HTTP.new(host, 443, nil).tap do |http|
      http.use_ssl = true
      http.max_retries = 0
      http.keep_alive_timeout = 15
      http.open_timeout = 4
      http.read_timeout = 6
    end
  end

  # Measure start-to-start so downloads, parsing and writes count toward the gap.
  def pace(host)
    limit = RATE_LOCK.synchronize { LIMITS[host] ||= { lock: Mutex.new } }
    limit.fetch(:lock).synchronize do
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      wait = limit.fetch(:next_start, now) - now
      sleep(wait) if wait.positive?
      limit[:next_start] = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 1
    end
  end
end
