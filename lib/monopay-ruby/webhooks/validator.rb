module MonopayRuby
  module Webhooks
    class Validator
      attr_reader :error_messages

      # Initialize service
      #
      # @param [ActionDispatch::Request] request
      # @example Usage
      # class SomeController < ApplicationController
      #   skip_before_action :verify_authenticity_token, only: [:webhook]
      #
      #   def webhook
      #     validator = MonopayRuby::Webhooks::Validator.new(request)
      #
      #     if validator.valid?
      #       # do something with webhook data
      #
      #       head :ok
      #     else
      #       flash[:error] = validator.error_messages.join(", ")
      #
      #       # do something
      #
      #        head :unprocessable_entity
      #     end
      #   end
      # end
      def initialize(request)
        @request = request
        @webhook_data = @request.raw_post
        @error_messages = []
      end

      # Validate webhook data signature with public key
      #
      # @return [Boolean] true if valid, false if not valid
      def valid?
        return false if @webhook_data.nil?
        if @request.headers["X-Sign"].to_s.strip.empty?
          @error_messages << "Webhook aren't authorized. X-Sign header is missing."
          return false
        end

        key_service = MonopayRuby::Webhooks::PublicKey.fetch
        return true if key_service.key && verified?(key_service.key)

        # Verification failed with the cached key: Monobank may have rotated it, refetch once
        if key_service.key
          refreshed = MonopayRuby::Webhooks::PublicKey.fetch(refresh: true)
          return true if !refreshed.equal?(key_service) && refreshed.key && verified?(refreshed.key)

          key_service = refreshed
        end

        if key_service.key
          @error_messages << "Webhook aren't authorized. Might be signature is invalid or webhook data is modified."
        else
          @error_messages << key_service.error_messages
        end

        false
      end

      private

      # @param [String] public_key PEM public key
      # @return [Boolean] true if signature matches webhook data, false if it doesn't or is malformed
      def verified?(public_key)
        openssl_ec = OpenSSL::PKey::EC.new(public_key)
        openssl_ec.check_key

        openssl_ec.verify(digest, signature, @webhook_data)
      rescue OpenSSL::PKey::PKeyError
        # Malformed (e.g. forged junk) signature
        false
      end

      # Get signature from request headers
      #
      # @return [String] signature
      def signature
        @signature ||= Base64.decode64(@request.headers["X-Sign"])
      end

      # Get digest from OpenSSL
      #
      # @return [OpenSSL::Digest] digest
      def digest
        @digest ||= OpenSSL::Digest.new("SHA256")
      end
    end
  end
end
