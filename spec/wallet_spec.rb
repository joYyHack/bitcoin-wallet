# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'
require 'bitcoin'
require_relative '../lib/api/mempool'
require_relative '../lib/wallet/wallet_manager'
require_relative '../lib/wallet/wallet'
require_relative '../lib/errors/wallet_errors'
# ensure Bitcoin::Wallet is loaded

RSpec.describe WalletManager do # rubocop:disable Metrics/BlockLength
  let(:tmpdir) { Dir.mktmpdir }
  before do
    # override the storage folder to a temp dir
    stub_const('WalletManager::FOLDER', tmpdir)
  end

  let(:network) { :signet }
  let(:manager) { WalletManager.new(network: network) }

  describe '#any?' do
    context 'when no wallets exist' do
      it 'returns false for any? without name' do
        expect(manager.any?).to be false
      end

      it 'returns false for any? with specific name' do
        expect(manager.any?('foo')).to be false
      end
    end

    context 'after creating a wallet' do
      let(:name) { 'alice' }
      before { manager.create(name) }

      it 'returns true for any? without name' do
        expect(manager.any?).to be true
      end

      it 'returns true for any?(name)' do
        expect(manager.any?(name)).to be true
      end

      it 'returns false for any? with another name' do
        expect(manager.any?('bob')).to be false
      end
    end
  end

  describe '#create' do
    let(:name) { 'bob' }

    it 'raises if name already exists' do
      manager.create(name)
      expect do
        manager.create(name)
      end.to raise_error(WalletErrors::WalletNameAlreadyExists)
    end

    it 'writes a wallet file and returns a Wallet' do
      wallet = manager.create(name)
      expect(wallet).to be_a(Wallet)
      path = File.join(tmpdir, network.to_s, name)
      expect(File).to exist(path)
      # file contents should match payload
      payload = File.read(path).strip
      expect(payload).to eq(wallet.master_key.to_payload.bth)
    end
  end

  describe '#restore' do # rubocop:disable Metrics/BlockLength
    let(:name1) { 'charlie' }
    let(:mk1)   { Bitcoin::Wallet::MasterKey.generate }
    let(:words) { mk1.mnemonic }

    before do
      # manually save a wallet so we can detect duplicates
      manager.send(:save_to_file, name1, mk1)
    end

    it 'raises if name is empty' do
      expect { manager.restore('', words) }
        .to raise_error(WalletErrors::WalletNameRequired)
    end

    it 'raises if name already exists' do
      expect { manager.restore(name1, words) }
        .to raise_error(WalletErrors::WalletNameAlreadyExists)
    end

    it 'raises if key already exists under a different name' do
      # new name but same payload via mk1.mnemonic
      expect { manager.restore('delta', words) }
        .to raise_error(WalletErrors::WalletDuplicateKey)
    end

    it 'creates a new wallet from mnemonic' do
      mk2 = Bitcoin::Wallet::MasterKey.generate
      words2 = mk2.mnemonic
      wallet = manager.restore('echo', words2)
      expect(wallet).to be_a(Wallet)
      # file persisted
      path = File.join(tmpdir, network.to_s, 'echo')
      expect(File).to exist(path)
      expect(File.read(path).strip).to eq(wallet.master_key.to_payload.bth)
    end
  end

  describe '#fetch_all' do
    it 'returns [] when no directory' do
      expect(manager.fetch_all).to eq([])
    end

    it 'returns existing wallets sorted by name' do
      # create two wallets
      manager.create('zeta')
      manager.create('alpha')
      all = manager.fetch_all
      expect(all.map(&:name)).to eq(%w[alpha zeta])
    end
  end

  describe 'private helpers' do
    describe '#key_exists?' do
      let(:mk) { Bitcoin::Wallet::MasterKey.generate }
      let(:words) { mk.mnemonic }

      it 'returns false if no dir' do
        expect(manager.key_exists?(mk)).to be false
      end

      it 'returns true when saved payload matches' do
        manager.send(:save_to_file, 'foo', mk)
        expect(manager.key_exists?(mk)).to be true
      end
    end
  end
end
