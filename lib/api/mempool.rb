# frozen_string_literal: true

require 'dotenv'
require 'httparty'
Dotenv.load

##
# Mempool
#
# Mempool module provides methods for interacting with the mempool API.
module Mempool
  network_raw = ENV['DEFAULT_NETWORK'].to_s.strip
  DEFAULT_NETWORK = network_raw.empty? ? :signet : network_raw

  BASE_URL = "https://mempool.space/#{DEFAULT_NETWORK}/api"
  TX_BASE_URL = "https://mempool.space/#{DEFAULT_NETWORK}/tx"

  HTTP_ERRORS = [HTTParty::Error, SocketError, Net::OpenTimeout].freeze

  ##
  # Fetch all unspent outputs (UTXOs) for a given address.
  #
  # @param address [String] address
  # @return [Array<Hash>] List of UTXOs
  def utxo(address)
    get_json("/address/#{address}/utxo")
  end

  ##
  # Get the recommended fee rate.
  #
  # @return [Integer, nil] Fee rate or nil if lookup fails
  def fetch_fee_rate
    res = HTTParty.get("#{BASE_URL}/v1/fees/recommended", timeout: 3)
    res.parsed_response['fastestFee'] if res.success?
  rescue *HTTP_ERRORS => e
    warn "Fee-rate lookup failed (#{e.class}): #{e.message}; using default"
  end

  ##
  # Broadcast a raw transaction hex to the network.
  #
  # @param hex [String] Raw transaction hex string
  # @return [String] Parsed response (usually the TXID)
  def broadcast(hex)
    res = HTTParty.post(
      "#{BASE_URL}/tx",
      body: hex,
      headers: { 'Content-Type' => 'text/plain' }
    )

    raise MempoolErrors::MempoolBroadcastError, "HTTP #{res.code}: #{res.parsed_response}" unless res.success?

    res.parsed_response
  end

  ##
  # Build a URL to view a transaction in the block explorer.
  #
  # @param txid [String] Transaction ID (hex)
  # @return [String] Full explorer URL
  def explorer_url(txid)
    "#{TX_BASE_URL}/#{txid}"
  end

  private

  ##
  # Internal helper to perform GET requests and parse JSON.
  #
  # @param path [String] API path (e.g. '/address/.../utxo')
  # @return [Object] Parsed JSON response
  def get_json(path)
    r = HTTParty.get(BASE_URL + path)
    raise "HTTP #{r.code}: #{r.message}" unless r.success?

    r.parsed_response
  rescue *HTTP_ERRORS => e
    warn "HTTP error #{e.class}: #{e.message}"
    raise
  end
end
