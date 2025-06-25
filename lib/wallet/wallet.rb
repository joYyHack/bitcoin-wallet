# frozen_string_literal: true

class Wallet
  include Mempool

  attr_reader :master_key, :child_key, :name

  def initialize(name:, master_key:)
    @name = name
    @master_key = master_key
    @child_key = derive
  end

  def address
    @child_key.addr
  end

  def balance
    utxo(address).sum { |t| t['value'].to_d }
  end

  private

  def derive(index = 0)
    @master_key.derive("m/84'/1'/0'/0/#{index}")
  end
end
