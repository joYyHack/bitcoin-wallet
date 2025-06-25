# frozen_string_literal: true

require 'bigdecimal/util'

module Utils
  SATS_PER_BTC = '100_000_000'.to_d

  def sats(btc)
    (btc.to_d * SATS_PER_BTC).to_i
  end

  def btc(sat)
    (sat.to_d / SATS_PER_BTC).to_s('F')
  end
end
