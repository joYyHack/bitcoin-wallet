# frozen_string_literal: true

##
# WalletManager
#
# Manages wallet files on disk for a given Bitcoin network.
# Provides methods to list, create, and restore HD wallets.
class WalletManager
  FOLDER = './wallets'

  attr_reader :wallets

  ##
  # @param network [Symbol] :mainnet, :testnet, :signet, etc.
  # Sets the Bitcoin network and loads existing wallets.
  def initialize(network:)
    @network = network
    Bitcoin.chain_params = network

    @wallets = fetch_all
  end

  ##
  # Check presence of any wallet files or a specific wallet.
  #
  # @param wallet_name [String, nil] if given, checks that filename exists
  # @return [Boolean]
  def any?(wallet_name = nil)
    dir = "#{FOLDER}/#{@network}"
    return false unless Dir.exist?(dir)

    return File.exist?("#{dir}/#{wallet_name}") if wallet_name

    Dir.children(dir).any?
  end

  ##
  # Check if a master key payload already exists on disk.
  #
  # @param master_key [Bitcoin::Wallet::MasterKey]
  # @return [Boolean]
  def key_exists?(master_key)
    dir = "#{FOLDER}/#{@network}"
    return false unless Dir.exist?(dir)

    payload_hex = master_key.to_payload.bth

    Dir.children(dir).any? do |file|
      File.read("#{dir}/#{file}") == payload_hex
    end
  end

  ##
  # Load all wallets from disk into Wallet instances.
  #
  # @return [Array<Wallet>] sorted by wallet.name
  def fetch_all
    dir = "#{FOLDER}/#{@network}"
    return [] unless Dir.exist?(dir)

    Dir.children(dir).map { |f| restore_from_file(f) }.sort_by(&:name)
  end

  ##
  # Create and persist a new wallet.
  #
  # @param name [String] unique wallet identifier
  # @return [Wallet]
  def create(name)
    path = "#{FOLDER}/#{@network}/#{name}"
    raise WalletErrors::WalletNameAlreadyExists, 'Wallet name is already in use.' if File.exist?(path)

    master_key = Bitcoin::Wallet::MasterKey.generate
    save_to_file(name, master_key)
    wallet = wallet_from_master(name, master_key)

    @wallets << wallet
    wallet
  end

  ##
  # Restore a wallet from a mnemonic phrase.
  #
  # @param name [String] desired wallet name
  # @param mnemonic [Array<String>] the recovery words
  # @return [Wallet]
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

  ##
  # Instantiate a Wallet from a stored payload file.
  #
  # @param filename [String] the wallet file name
  # @return [Wallet]
  def restore_from_file(name)
    path = "#{FOLDER}/#{@network}/#{name}"
    raise WalletErrors::WalletNotFound, 'Wallet file does not exist.' unless File.exist?(path)

    payload = File.read(path).htb
    master_key = Bitcoin::Wallet::MasterKey.parse_from_payload(payload)
    wallet_from_master(name, master_key)
  end

  ##
  # Build a Wallet instance from a master key
  #
  # @param name [String]
  # @param master_key [Bitcoin::Wallet::MasterKey]
  # @return [Wallet]
  def wallet_from_master(name, master_key)
    Wallet.new(
      name: name,
      master_key: master_key
    )
  end

  ##
  # Persist the master key payload to a file.
  #
  # @param name [String] wallet file name
  # @param master_key [Bitcoin::Wallet::MasterKey]
  def save_to_file(name, master_key)
    dir = "#{FOLDER}/#{@network}"
    FileUtils.mkdir_p(dir)
    File.write("#{dir}/#{name}", master_key.to_payload.bth)
  end
end
