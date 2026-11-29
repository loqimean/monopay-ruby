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

      @mutex = Mutex.new

      class << self
        # Process-wide cached key service, shared by every Validator.
        # A failed fetch is never cached.
        #
        # @param [Boolean] refresh refetch the key (Monobank may rotate it), at most once per REFRESH_INTERVAL
        # @return [MonopayRuby::Webhooks::PublicKey] service with +key+ on success, +error_messages+ on failure
        def fetch(refresh: false)
          @mutex.synchronize do
            return @cached if @cached && !(refresh && refresh_due?)

            service = new
            return service unless service.request_key

            @fetched_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            @cached = service
          end
        end

        # Drop the cached key (for tests)
        def reset!
          @mutex.synchronize { @cached = @fetched_at = nil }
        end

        private

        def refresh_due?
          Process.clock_gettime(Process::CLOCK_MONOTONIC) - @fetched_at >= REFRESH_INTERVAL
        end
      end

      def initialize
        @error_messages = []
      end

      # Get public key from Monobank API
      #
      # @return [Boolean] true if key was successfully received, false otherwise
      def request_key
        begin
          response = RestClient.get(API_GET_KEY_URL, headers)
          response_body = JSON.parse(response.body)
          base64_key = JSON.parse(response.body)[PUBLIC_KEY_KEY]

          @key = Base64.decode64(base64_key)

          true
        rescue Exception => e
          # TODO: Check how for example Stripe or Liqpay handle errors
          response_body = JSON.parse(e.response.body)
          error_message = [e.message, response_body].join(", ")

          error_messages << error_message

          false
        end
      end
    end
  end
end
