# frozen_string_literal: true

require 'rspec'
require_relative '../lib/utils/utils'
require_relative '../lib/api/mempool'
require_relative '../lib/wallet/tx_handler'
require_relative '../lib/errors/tx_errors'

RSpec.describe TxHandler do # rubocop:disable Metrics/BlockLength
  let(:child_key) do
    # stub a minimal key with .pub.htb and .key.sign behavior
    pub = instance_double('Bitcoin::String', htb: 'pubkey_bytes'.htb)
    key = instance_double('Bitcoin::Key')
    allow(key).to receive(:sign).and_return('signature_bytes')
    instance_double('ChildKey', pub: pub, key: key)
  end

  let(:wallet) do
    instance_double(
      'Wallet',
      balance: 1_000,
      address: 'tb1qptyptqygca80tk642yrp2va9xfffpm73c6xd2t',
      child_key: child_key
    )
  end

  subject(:handler) { described_class.new(wallet) }

  describe '#send' do
    let(:to_address)   { 'tb1q8rgvt72gmypgzdu8wnenmvn06vlqdz6x4d3mvs' }
    let(:amount_sats)  { 400 }

    context 'when funds are insufficient' do
      before do
        # make fee high so change negative
        allow(handler).to receive(:estimate_fee).and_return(800)
      end

      it 'raises TxErrors::TxInsufficientBalance' do
        expect do
          handler.send(to_address, amount_sats)
        end.to raise_error(TxErrors::TxInsufficientBalance)
      end
    end
  end

  describe '#build_unsigned_tx' do
    let(:to_address)  { 'tb1qptyptqygca80tk642yrp2va9xfffpm73c6xd2t' }
    let(:amount_sats) { 200 }

    before do
      # stub utxo to return one UTXO worth 1_000 sats
      allow(handler)
        .to receive(:utxo)
        .with(wallet.address)
        .and_return([
                      { 'txid' => '00' * 32, 'vout' => 0,
                        'value' => 1_000 }
                    ])
    end

    it 'builds a Bitcoin::Tx with correct inputs and outputs' do
      tx = handler.build_unsigned_tx(to_address, amount_sats)
      expect(tx.in.size).to eq(1)
      expect(tx.out.size).to eq(2)
      # first output is payment
      expect(tx.out[0].value).to eq(amount_sats)
      # second output is change = balance - amount
      expect(tx.out[1].value).to eq(wallet.balance - amount_sats)
    end
  end

  describe '#estimate_fee' do
    it 'calculates fee based on vbytes and fee_rate' do
      # create a dummy tx with one input
      tx = Bitcoin::Tx.new
      tx.version = 2
      tx.in << Bitcoin::TxIn.new(out_point: Bitcoin::OutPoint.new('00' * 32, 0))
      # stub fee_rate to 2 sats/vbyte
      allow(handler).to receive(:fee_rate).and_return(2.0)
      # estimate_fee should return an integer
      fee = handler.estimate_fee(tx)
      expect(fee).to be_a(Integer)
      expect(fee).to be > 0
    end
  end
end
