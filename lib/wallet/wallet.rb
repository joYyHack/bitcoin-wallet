# frozen_string_literal: true

##
# Wallet
#
# Wallet represents a single HD wallet instance.
# It holds the master key and a derived child key, and provides
# methods to get the current address and balance.
class Wallet
  include Mempool

  attr_reader :master_key, :child_key, :name

  ##
  # Initialize a new Wallet.
  #
  # @param name [String] Unique wallet identifier
  # @param master_key [Bitcoin::Wallet::MasterKey] The HD master key
  def initialize(name:, master_key:)
    @name = name
    @master_key = master_key
    # Derive default child key at index 0
    @child_key = derive
  end

  ##
  # Returns the current child key's address (P2WPKH).
  #
  # @return [String] Bitcoin address
  def address
    @child_key.addr
  end

  ##
  # Fetches all UTXOs for this wallet's address and sums their values.
  #
  # @return [BigDecimal] Total balance in BTC
  def balance
    utxo(address).sum { |t| t['value'].to_d }
  end

  private

  ##
  # Derive a child key from the master key using BIP84 path:
  #   m/84'/1'/0'/0/<index>
  #
  # @param index [Integer] Child index (default: 0)
  # @return [Bitcoin::Key] Derived child key
  def derive(index = 0)
    @master_key.derive("m/84'/1'/0'/0/#{index}")
  end
end
