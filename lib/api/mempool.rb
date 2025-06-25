# frozen_string_literal: true

require 'dotenv'
require 'httparty'
Dotenv.load

module Mempool
  BASE_URL    = "https://mempool.space/#{ENV['DEFAULT_NETWORK']}/api"
  TX_BASE_URL = "https://mempool.space/#{ENV['DEFAULT_NETWORK']}/tx"

  HTTP_ERRORS = [HTTParty::Error, SocketError, Net::OpenTimeout].freeze

  def utxo(address)
    get_json("/address/#{address}/utxo")
  end

  def tx(id)
    get_json("/tx/#{id}")
  end

  def fetch_fee_rate
    r = HTTParty.get("#{BASE_URL}/v1/fees/recommended", timeout: 3)
    r.parsed_response['fastestFee'] if r.success?
  rescue *HTTP_ERRORS => e
    warn "Fee-rate lookup failed (#{e.class}): #{e.message}; using default"
  end

  def broadcast(hex)
    r = HTTParty.post(
      "#{BASE_URL}/tx",
      body: hex,
      headers: { 'Content-Type' => 'text/plain' }
    )

    raise MempoolErrors::MempoolBroadcastError, "HTTP #{r.code}: #{r.parsed_response}" unless r.success?

    r.parsed_response
  end

  def explorer_url(txid)
    "#{TX_BASE_URL}/#{txid}"
  end

  private

  def get_json(path)
    r = HTTParty.get(BASE_URL + path)
    raise "HTTP #{r.code}: #{r.message}" unless r.success?

    r.parsed_response
  rescue *HTTP_ERRORS => e
    warn "HTTP error #{e.class}: #{e.message}"
    raise
  end
end
