# frozen_string_literal: true

require 'tty-prompt'
require 'tty-font'
require 'tty-spinner'
require 'tty-box'
require 'pastel'
require 'json'

require_relative 'utils/utils'
require_relative 'api/mempool'

##
# CLI: Command-Line Interface for the Bitcoin Wallet application.
#
# Provides interactive menus to:
#  - list and open existing wallets
#  - create new wallets
#  - restore from mnemonic
#  - send transactions
class CLI # rubocop:disable Metrics/ClassLength
  include Mempool
  include Utils

  name_raw = ENV['WALLET_NAME'].to_s.strip
  WALLET_NAME = name_raw.empty? ? 'btc_wallet' : name_raw

  network_raw = ENV['DEFAULT_NETWORK'].to_s.strip
  DEFAULT_NETWORK = network_raw.empty? ? :signet : network_raw

  ##
  # Initialize the CLI environment:
  #  - Set up colors, font, spinner, and prompt
  #  - Build and store the ASCII title banner
  #  - Wire the ESC key to return to login menu
  def initialize
    @pastel = Pastel.new
    @font = TTY::Font.new('3d')
    @loading_spinner = TTY::Spinner.new('Loading...:spinner', format: :bouncing_ball, hide_cursor: false, clear: true)
    @prompt = TTY::Prompt.new(quiet: true)
    @title = @pastel.white("#{@font.write(WALLET_NAME.gsub(/\s+/, '_'))}\n")

    # Pressing ESC at any prompt returns to the login menu
    @prompt.on(:keyescape) do
      clear_screen_and_print_title
      login
    end
  end

  ##
  # Entry point: Clear screen, show title, run spinner, then show login menu.
  def start
    clear_screen_and_print_title

    @loading_spinner.auto_spin
    @wallet_manager = WalletManager.new(network: DEFAULT_NETWORK)
    @loading_spinner.stop

    login
  end

  ##
  # Main login menu:
  #  - My wallets (if any exist)
  #  - Create new wallet
  #  - Restore wallet from mnemonic
  #  - Exit application
  def login
    @prompt.select('', filter: true) do |menu|
      menu.enum '.'
      menu.choice 'My wallets', -> { my_wallets } if @wallet_manager.any?
      menu.choice 'Create new wallet', -> { create_new_wallet }
      menu.choice 'Restore', -> { restore_wallet }
      menu.choice 'Exit', -> { exit }
    end
  end

  ##
  # List existing wallets and allow the user to select one or go back.
  # On selection, calls #menu for wallet operations.
  def my_wallets # rubocop:disable Metrics/MethodLength
    @loading_spinner.auto_spin
    choices = @wallet_manager.wallets.map do |w|
      {
        name: "#{w.name} (#{w.address}, #{btc(w.balance)} BTC (unconfirmed))",
        value: -> { menu(w, back_to: :my_wallets) }
      }
    end
    @loading_spinner.stop

    @prompt.select('Select a wallet:', filter: true, quiet: false) do |menu|
      menu.enum '.'
      menu.choices choices
      menu.choice 'Back', -> { back(:login) }
    end
  end

  ##
  # Create a new wallet:
  #  - Prompt for a unique name
  #  - Generate keys & mnemonic
  #  - Display address, balance, and mnemonic
  #  - Save wallet to disk
  #  - Then show the wallet menu
  def create_new_wallet # rubocop:disable Metrics/AbcSize,Metrics/MethodLength
    name = @prompt.ask('Enter wallet name (press Esc to exit):') do |q|
      q.required true
      q.validate(/\A[a-zA-Z0-9_]+\z/, 'Letters, numbers & underscores only.')
      q.validate(->(input) { !@wallet_manager.any?(input) }, 'Name already in use.') # rubocop:disable Style/InverseMethods
      q.modify :strip
    end

    begin
      @loading_spinner.auto_spin
      wallet = @wallet_manager.create(name)
      @loading_spinner.stop

      @prompt.ok("Wallet #{name} created successfully!")
      @prompt.say("Address: #{wallet.address}\tBalance: #{btc(wallet.balance)} BTC (unconfirmed)")
      @prompt.warn('Save this mnemonic phrase securely; it is the only recovery method:')

      box = TTY::Box.warn(
        wallet.master_key.mnemonic
              .each_slice(3)
              .map { |line| line.join(' ') }
              .join("\n")
      )
      print box

      menu(wallet, back_to: :login)
    rescue StandardError => e
      @loading_spinner.stop
      @prompt.error("Wallet creation failed: #{e.class}: #{e.message}")
      login
    end
  end

  ##
  # Restore a wallet from mnemonic:
  #  - Prompt for a unique wallet name
  #  - Prompt for the mnemonic words
  #  - Attempt restore and save
  #  - On success, show wallet menu; on failure, go back to login
  def restore_wallet # rubocop:disable Metrics/AbcSize,Metrics/MethodLength
    name = @prompt.ask('Enter wallet name (press Esc to exit):') do |q|
      q.required true
      q.validate(/\A[a-zA-Z0-9_]+\z/, 'Letters, numbers & underscores only.')
      q.validate(->(input) { !@wallet_manager.any?(input) }, 'Name already in use.') # rubocop:disable Style/InverseMethods
      q.modify :strip
    end

    mnemonic = @prompt.ask('Enter your mnemonic (press Esc to exit):') do |q|
      q.required true
      q.modify :strip
    end

    begin
      @loading_spinner.auto_spin
      wallet = @wallet_manager.restore(name, mnemonic.split.map(&:strip))
      @loading_spinner.stop

      @prompt.ok("Wallet #{name} restored successfully!")
      @prompt.say("Address: #{wallet.address}\tBalance: #{btc(wallet.balance)} BTC")

      menu(wallet, back_to: :login)
    rescue WalletErrors::WalletError, SecurityError, StandardError => e
      @loading_spinner.stop
      @prompt.error("Wallet restore failed: #{e.class}: #{e.message}")

      login
    end
  end

  ##
  # Display the per-wallet menu:
  #  - Send BTC
  #  - Back to previous menu (specified by back_to symbol)
  #
  # @param wallet [Wallet] the open wallet
  # @param back_to [Symbol] method to go back to (e.g. :my_wallets)
  def menu(wallet, back_to:)
    @prompt.select('', filter: true, quiet: false) do |menu|
      menu.enum '.'
      menu.choice 'Send', -> { send(wallet) }
      menu.choice 'Back', -> { back(back_to) }
    end
  end

  ##
  # Prompt user to send a transaction:
  #  - Ask for destination address (validates format)
  #  - Ask for amount in BTC (converts to satoshis)
  #  - Build, sign, and broadcast via TxHandler
  #  - Show success or error message
  def send(wallet) # rubocop:disable Metrics/AbcSize,Metrics/MethodLength
    to_address = @prompt.ask('Enter destination address (press Esc to exit):') do |q|
      q.required true
      q.modify :strip
      q.validate(lambda { |input|
        begin
          !Bitcoin::Script.parse_from_addr(input).nil?
        rescue StandardError
          false
        end
      }, 'Invalid Bitcoin address.')
    end

    amount = @prompt.ask('Amount (BTC) (press Esc to exit):', convert: :float) do |q|
      q.required true
      q.modify :strip
      q.messages[:convert?] = 'Invalid number. e.g. 0.01'
    end

    begin
      @loading_spinner.auto_spin
      handler = TxHandler.new(wallet)
      txid = handler.send(to_address, sats(amount))
      @loading_spinner.stop

      @prompt.ok("Transaction sent! TXID: #{txid}")
      @prompt.say("Track it at: #{explorer_url(txid)}")
    rescue MempoolErrors::MempoolBroadcastError, StandardError => e
      @loading_spinner.stop
      @prompt.error("Transaction failed: #{e.class}: #{e.message}")
    end

    menu(wallet, back_to: :my_wallets)
  end

  ##
  # Generic navigation helper:
  #  - Clears screen, prints title, then calls the given method.
  #
  # @param back_to [Symbol] name of method to invoke next
  def back(back_to)
    clear_screen_and_print_title
    method(back_to).call
  end

  ##
  # Exit the CLI application gracefully:
  #  - Clear the screen, re-print title, then terminate
  def exit
    clear_screen_and_print_title
    Kernel.exit
  end

  ##
  # Clear the console and re-print the title banner
  def clear_screen_and_print_title
    clear_screen
    @prompt.say(@title)
  end

  ##
  # Clear the terminal (works on macOS/Linux and Windows)
  def clear_screen
    system('clear') || system('cls')
  end
end
