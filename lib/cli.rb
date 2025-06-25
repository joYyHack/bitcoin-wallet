# frozen_string_literal: true

require 'tty-prompt'
require 'tty-font'
require 'tty-spinner'
require 'tty-box'
require 'pastel'
require 'json'

require_relative 'utils/utils'
require_relative 'api/mempool'

class CLI
  include Mempool
  include Utils

  def initialize
    @pastel = Pastel.new
    @font = TTY::Font.new('3d')
    @loading_spinner = TTY::Spinner.new('Loading...:spinner', format: :bouncing_ball, hide_cursor: false, clear: true)
    @prompt = TTY::Prompt.new(quiet: true)
    @title = @pastel.white("#{@font.write(ENV['WALLET_NAME'])}\n")

    @prompt.on(:keyescape) do
      clear_screen_and_print_title
      login
    end
  end

  def start
    clear_screen_and_print_title

    @loading_spinner.auto_spin

    @wallet_manager = WalletManager.new(network: ENV['DEFAULT_NETWORK'])

    @loading_spinner.stop

    login
  end

  def login
    @prompt.select('', filter: true) do |select|
      select.enum '.'
      select.choice 'My wallets', -> { my_wallets } if @wallet_manager.any?
      select.choice 'Create new wallet', -> { create_new_wallet }
      select.choice 'Restore',  -> { restore_wallet }
      select.choice 'Exit', -> { exit }
    end
  end

  def my_wallets
    @loading_spinner.auto_spin

    choices = @wallet_manager.wallets.map do |w|
      { name: "#{w.name} (#{w.address}, #{btc(w.balance)} BTC (can be unconfirmed))", value: lambda {
        menu(w, back_to: :my_wallets)
      } }
    end

    @loading_spinner.stop

    @prompt.select('Select a wallet:', filter: true, quiet: false) do |select|
      select.enum '.'
      select.choices choices
      select.choice 'Back', -> { back(:login) }
    end
  end

  def create_new_wallet
    name = @prompt.ask('Enter wallet name (press Esc to exit):') do |q|
      q.required true
      q.validate(/\A[a-zA-Z0-9_]+\z/, 'Name can only contain letters, numbers, and underscores.')
      q.validate(->(input) { !@wallet_manager.any?(input) }, 'This wallet name is already in use.')
      q.modify :strip
    end

    begin
      @loading_spinner.auto_spin
      wallet = @wallet_manager.create(name)
      @loading_spinner.stop

      @prompt.ok("Wallet #{name} created successfully!")
      @prompt.say("Wallet Address: #{wallet.address}\tBalance: #{btc(wallet.balance)} BTC (can be unconfirmed)")
      @prompt.warn('Save this mnemonic phrase securely, it is the only way to recover your wallet:')

      box = TTY::Box.warn(wallet.master_key.mnemonic.each_slice(3).map { |line| line.join(' ') }.join("\n"))

      print box
      puts wallet.master_key.mnemonic.join(' ')

      menu(wallet, back_to: :login)
    rescue StandardError => e
      @prompt.error("Wallet creation failed: #{e.class}:#{e.message}")
      @loading_spinner.stop
      login
    end
  end

  def restore_wallet
    name = @prompt.ask('Enter wallet name (press Esc to exit):') do |q|
      q.required true
      q.validate(/\A[a-zA-Z0-9_]+\z/, 'Name can only contain letters, numbers, and underscores.')
      q.validate(->(input) { !@wallet_manager.any?(input) }, 'This wallet name is already in use.')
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
      @prompt.say("Wallet Address: #{wallet.address}\tBalance: #{btc(wallet.balance)} BTC")

      menu(wallet, back_to: :login)
    rescue WalletErrors::WalletError, SecurityError => e
      @prompt.error("Wallet restoring failed: #{e.class}:#{e.message}")
      @loading_spinner.stop
      login
    end
  end

  def menu(wallet, back_to:)
    @prompt.select('', filter: true, quiet: false) do |select|
      select.enum '.'
      select.choice 'Send', -> { send(wallet) }
      select.choice 'Back', -> { back(back_to) }
    end
  end

  def send(wallet)
    to_address = @prompt.ask('Enter address to send to (press Esc to exit):') do |q|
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

    amount = @prompt.ask('Enter amount to send in BTC (press Esc to exit):', convert: :float) do |q|
      q.required true
      q.modify :strip
      q.messages[:convert?] = 'Invalid amount. Please enter a valid one. For example: 0.01'
    end

    begin
      @loading_spinner.auto_spin
      tx_handler = TransactionHandler.new(wallet)
      txid = tx_handler.send(to_address, sats(amount))
      @loading_spinner.stop

      @prompt.ok("Transaction successful! TXID: #{txid}")
      @prompt.say("You can track it at: #{explorer_url(txid)}")
    rescue RuntimeError => e
      @prompt.error("Transaction failed: #{e.message}")
      @prompt.warn('This may be due to a dust transaction. Please try sending a larger amount.')
    rescue StandardError => e
      @prompt.error("Transaction failed: #{e.class}:#{e.message}")
    end

    @loading_spinner.stop
    menu(wallet, back_to: :my_wallets)
  end

  def back(back_to)
    clear_screen_and_print_title
    method(back_to).call
  end

  def exit
    clear_screen_and_print_title
    Kernel.exit
  end

  def clear_screen_and_print_title
    clear_screen
    @prompt.say(@title)
  end

  def clear_screen
    system('clear') || system('cls')
  end
end
