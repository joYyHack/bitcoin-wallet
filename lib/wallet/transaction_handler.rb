# frozen_string_literal: true

class TransactionHandler
  include Mempool
  include Utils

  DEFAULT_FEE_RATE = 10.0
  MIN_FEE_RATE = 3.0

  def initialize(wallet)
    @wallet = wallet
    @child_key = wallet.child_key
    @address = wallet.address
  end

  def send(to_address, amount_sats)
    unsigned = build_unsigned_tx(to_address, amount_sats)
    fee = estimate_fee(unsigned)
    change = @wallet.balance - amount_sats - fee

    warn "\nBalance: #{btc(@wallet.balance)} BTC Send: #{amount_sats} sats Estimated fee: #{fee} sats Total: #{btc(amount_sats + fee)} BTC"

    raise TxErrors::TxInsufficientBalance, 'Insufficient funds' if change.negative?

    tx = build_and_sign_tx(to_address, amount_sats, change)
    broadcast(tx.to_hex)
  end

  def build_unsigned_tx(to_address, amount_sats)
    utxos = utxo(@address)

    Bitcoin::Tx.new.tap do |tx|
      tx.version = 2
      utxos.each { |utxo| tx.in << input(utxo) }
      tx.out << output(amount_sats, to_address)
      tx.out << output(@wallet.balance - amount_sats, @address)
    end
  end

  def estimate_fee(tx)
    dummy_key = @child_key.pub.htb
    dummy_sig = Array.new(72, 0).pack('C*')

    tx.in.each_with_index do |_, i|
      tx.in[i].script_witness = Bitcoin::ScriptWitness.new([dummy_sig, dummy_key])
    end

    vbytes = (tx.weight / 4.0).ceil
    (vbytes * fee_rate).ceil
  end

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

  def sign_tx(tx, utxos)
    script_pubkey = Bitcoin::Script.parse_from_addr(@address)

    utxos.each_with_index do |utxo, i|
      sighash = tx.sighash_for_input(i, script_pubkey, amount: utxo['value'], sig_version: :witness_v0)
      sig = @child_key.key.sign(sighash) + [Bitcoin::SIGHASH_TYPE[:all]].pack('C')
      tx.in[i].script_witness = Bitcoin::ScriptWitness.new([sig, @child_key.pub.htb])
    end
  end

  private

  def fee_rate
    [(fetch_fee_rate || DEFAULT_FEE_RATE).to_f, MIN_FEE_RATE].max
  end

  def output(value, address)
    Bitcoin::TxOut.new(value: value, script_pubkey: Bitcoin::Script.parse_from_addr(address))
  end

  def input(utxo)
    Bitcoin::TxIn.new(out_point: Bitcoin::OutPoint.new(utxo['txid'].rhex, utxo['vout']))
  end
end
