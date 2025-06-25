# frozen_string_literal: true

class WalletManager
  FOLDER = './wallets'

  attr_reader :wallets

  def initialize(network:)
    @network = network
    Bitcoin.chain_params = network

    @wallets = fetch_all
  end

  def any?(wallet_name = nil)
    dir = "#{FOLDER}/#{@network}"
    return false unless Dir.exist?(dir)

    return File.exist?("#{dir}/#{wallet_name}") if wallet_name

    Dir.children(dir).any?
  end

  def key_exists?(master_key)
    dir = "#{FOLDER}/#{@network}"
    payload_hex = master_key.to_payload.bth

    Dir.exist?(dir) && Dir.children(dir).any? do |file|
      File.read("#{dir}/#{file}") == payload_hex
    end
  end

  def fetch_all
    dir = "#{FOLDER}/#{@network}"
    return [] unless Dir.exist?(dir)

    Dir.children(dir).map { |f| restore_from_file(f) }.sort_by(&:name)
  end

  def create(name)
    path = "#{FOLDER}/#{@network}/#{name}"
    raise WalletErrors::WalletNameAlreadyExists, 'Wallet name is already in use.' if File.exist?(path)

    master_key = Bitcoin::Wallet::MasterKey.generate
    save_to_file(name, master_key)
    wallet = wallet_from_master(name, master_key)

    @wallets << wallet
    wallet
  end

  def restore(name, mnemonic)
    raise WalletErrors::WalletNameRequired, 'Wallet name is required.' if name.to_s.empty?
    raise WalletErrors::WalletNameAlreadyExists, 'Wallet name is already in use.' if any?(name)

    master_key = Bitcoin::Wallet::MasterKey.recover_from_words(mnemonic)
    raise WalletErrors::WalletDuplicateKey, 'That wallet key already exists.' if key_exists?(master_key)

    save_to_file(name, master_key)
    wallet = wallet_from_master(name, master_key)

    @wallets << wallet
    wallet
  end

  private

  def restore_from_file(name)
    path = "#{FOLDER}/#{@network}/#{name}"
    raise WalletErrors::WalletNotFound, 'Wallet file does not exist.' unless File.exist?(path)

    payload = File.read(path).htb
    master_key = Bitcoin::Wallet::MasterKey.parse_from_payload(payload)
    wallet_from_master(name, master_key)
  end

  def wallet_from_master(name, master_key)
    Wallet.new(
      name: name,
      master_key: master_key
    )
  end

  def save_to_file(name, master_key)
    dir = "#{FOLDER}/#{@network}"
    FileUtils.mkdir_p(dir)
    File.write("#{dir}/#{name}", master_key.to_payload.bth)
  end
end
