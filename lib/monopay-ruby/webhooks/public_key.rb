require "rest-client"
require "base64"
require "json"

module MonopayRuby
  module Webhooks
    class PublicKey < MonopayRuby::Base
      attr_reader :error_messages, :key

      API_GET_KEY_URL = "#{API_URL}/merchant/pubkey".freeze
      PUBLIC_KEY_KEY = "key".freeze
      # Minimum seconds between forced refetches, so forged webhooks can't force a fetch each time
      REFRESH_INTERVAL = 60
      # The fetch runs under the class mutex, so a slow endpoint would park every webhook thread
      OPEN_TIMEOUT = 5
      TIMEOUT = 10

      @mutex = Mutex.new

      class << self
        # Process-wide cached key service, shared by every Validator.
        # A failed fetch is never cached; a failed refresh keeps the old key and still waits
        # REFRESH_INTERVAL before the next attempt.
        #
        # @param [Boolean] refresh refetch the key (Monobank may rotate it), at most once per REFRESH_INTERVAL
        # @return [MonopayRuby::Webhooks::PublicKey] service with +key+ on success, +error_messages+ on failure
        def fetch(refresh: false)
          @mutex.synchronize do
            return @cached if @cached && !(refresh && refresh_due?)

            @attempted_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            service = new
            @cached = service if service.request_key
            service
          end
        end

        # Drop the cached key (for tests)
        def reset!
          @mutex.synchronize { @cached = @attempted_at = nil }
        end

        private

        def refresh_due?
          Process.clock_gettime(Process::CLOCK_MONOTONIC) - @attempted_at >= REFRESH_INTERVAL
        end
      end

      def initialize
        @error_messages = []
      end

      # Get public key from Monobank API
      #
      # @return [Boolean] true if key was successfully received, false otherwise
      def request_key
        response = RestClient::Request.execute(
          method: :get, url: API_GET_KEY_URL, headers: headers, open_timeout: OPEN_TIMEOUT, timeout: TIMEOUT
        )
        @key = Base64.decode64(JSON.parse(response.body).fetch(PUBLIC_KEY_KEY))

        true
      rescue StandardError => e
        # TODO: Check how for example Stripe or Liqpay handle errors
        error_messages << [e.message, error_details(e)].compact.join(", ")

        false
      end

      private

      # Parsed error body, if the error carries a response (timeouts and socket errors don't)
      def error_details(error)
        body = error.response&.body if error.respond_to?(:response)
        body && JSON.parse(body)
      rescue JSON::ParserError
        body
      end
    end
  end
end
