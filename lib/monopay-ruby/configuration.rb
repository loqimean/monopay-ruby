class MonopayRuby::Configuration
  attr_accessor :api_token

  def initialize
    # MONOBANK_API_TOKEN is the old name, kept so existing setups keep working
    @api_token = ENV["MONOPAY_API_TOKEN"] || ENV["MONOBANK_API_TOKEN"]
  end
end
