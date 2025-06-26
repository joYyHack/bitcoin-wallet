# frozen_string_literal: true

##
# TxHandler
#
# Builds, signs, and broadcasts Bitcoin transactions
class TxHandler
  include Mempool
  include Utils

  DEFAULT_FEE_RATE = 10.0
  MIN_FEE_RATE = 3.0

  ##
  # Initialize a handler for a specific wallet.
  #
  # @param wallet [Wallet] the wallet instance
  def initialize(wallet)
    @wallet = wallet
    @child_key = wallet.child_key
    @address = wallet.address
  end

  ##
  # Build, sign, and broadcast a payment transaction.
  #
  # @param to_address [String] destination address
  # @param amount_sats [Integer] amount to send in sats
  # @return [String] the broadcast transaction ID
  def send(to_address, amount_sats)
    unsigned = build_unsigned_tx(to_address, amount_sats)
    fee = estimate_fee(unsigned)
    change = @wallet.balance - amount_sats - fee

    warn <<~MSG
      \nBalance: #{btc(@wallet.balance)}
      BTC Send: #{amount_sats} sats
      Estimated fee: #{fee} sats
      Total: #{btc(amount_sats + fee)} BTC
    MSG

    raise TxErrors::TxInsufficientBalance, 'Insufficient funds' if change.negative?

    tx = build_and_sign_tx(to_address, amount_sats, change)
    broadcast(tx.to_hex)
  end

  ##
  # Construct a raw unsigned transaction spending all UTXOs.
  #
  # @param to_address [String] payment recipient address
  # @param amount_sats [Integer] amount to send in sats
  # @return [Bitcoin::Tx] unsigned transaction
  def build_unsigned_tx(to_address, amount_sats)
    utxos = utxo(@address)

    Bitcoin::Tx.new.tap do |tx|
      tx.version = 2
      utxos.each { |utxo| tx.in << input(utxo) }
      tx.out << output(amount_sats, to_address)
      tx.out << output(@wallet.balance - amount_sats, @address)
    end
  end

  ##
  # Estimate transaction fee.
  #
  # @param tx [Bitcoin::Tx] unsigned transaction
  # @return [Integer] estimated fee in satoshis
  def estimate_fee(tx) # rubocop:disable Naming/MethodParameterName
    mock_sig = Array.new(72, 0).pack('C*')

    tx.in.each_with_index do |_, i|
      tx.in[i].script_witness = Bitcoin::ScriptWitness.new([mock_sig, @child_key.pub.htb])
    end

    vbytes = (tx.weight / 4.0).ceil
    (vbytes * fee_rate).ceil
  end

  ##
  # Build a transaction and sign it.
  #
  # @param to_address [String] payment recipient address
  # @param amount_sats [Integer] satoshis to send
  # @param change [Integer] satoshis to return as change
  # @return [Bitcoin::Tx] signed transaction ready for broadcast
  def build_and_sign_tx(to_address, amount_sats, change)
    utxos = utxo(@address)

    Bitcoin::Tx.new.tap do |tx|
      tx.version = 2
      utxos.each { |utxo| tx.in << input(utxo) }
      tx.out << output(amount_sats, to_address)
      tx.out << output(change, @address) if change.positive?

      sign_tx(tx, utxos)
    end
  end

  ##
  # Sign each input of the transaction
  #
  # @param tx [Bitcoin::Tx] transaction to sign
  # @param utxos [Array<Hash>] utxos
  # @return [Bitcoin::Tx] the signed transaction
  def sign_tx(tx, utxos) # rubocop:disable Naming/MethodParameterName
    script_pubkey = Bitcoin::Script.parse_from_addr(@address)

    utxos.each_with_index do |utxo, i|
      sighash = tx.sighash_for_input(i, script_pubkey, amount: utxo['value'], sig_version: :witness_v0)
      sig = @child_key.key.sign(sighash) + [Bitcoin::SIGHASH_TYPE[:all]].pack('C')
      tx.in[i].script_witness = Bitcoin::ScriptWitness.new([sig, @child_key.pub.htb])
    end
  end

  private

  ##
  # Get the fee rate.
  #
  # @return [Float] fee rate to use
  def fee_rate
    [(fetch_fee_rate || DEFAULT_FEE_RATE).to_f, MIN_FEE_RATE].max
  end

  ##
  # Create a transaction output.
  #
  # @param value [Integer] satoshis to send
  # @param address [String] address
  # @return [Bitcoin::TxOut] new TxOut
  def output(value, address)
    Bitcoin::TxOut.new(value: value, script_pubkey: Bitcoin::Script.parse_from_addr(address))
  end

  ##
  # Create a transaction input.
  #
  # @param utxo [Hash] utxo
  # @return [Bitcoin::TxIn] new TxIn
  def input(utxo)
    Bitcoin::TxIn.new(out_point: Bitcoin::OutPoint.new(utxo['txid'].rhex, utxo['vout']))
  end
end
