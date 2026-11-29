# frozen_string_literal: true

RSpec.describe MonopayRuby::Configuration do
  describe "#api_token" do
    around do |example|
      saved = ENV.to_h.slice("MONOPAY_API_TOKEN", "MONOBANK_API_TOKEN")
      ENV.delete("MONOPAY_API_TOKEN")
      ENV.delete("MONOBANK_API_TOKEN")
      example.run
    ensure
      ENV.delete("MONOPAY_API_TOKEN")
      ENV.delete("MONOBANK_API_TOKEN")
      ENV.update(saved)
    end

    it "returns api_token" do
      expect(subject.api_token).to eq(nil)
    end

    it "is configurable" do
      subject.api_token = "test"

      expect(subject.api_token).to eq("test")
    end

    it "is configurable via MONOPAY_API_TOKEN" do
      ENV["MONOPAY_API_TOKEN"] = "test"

      expect(subject.api_token).to eq("test")
    end

    it "falls back to MONOBANK_API_TOKEN" do
      ENV["MONOBANK_API_TOKEN"] = "legacy"

      expect(subject.api_token).to eq("legacy")
    end

    it "prefers MONOPAY_API_TOKEN over MONOBANK_API_TOKEN" do
      ENV["MONOPAY_API_TOKEN"] = "new"
      ENV["MONOBANK_API_TOKEN"] = "legacy"

      expect(subject.api_token).to eq("new")
    end
  end
end
