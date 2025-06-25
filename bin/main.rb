#!/usr/bin/env ruby
# frozen_string_literal: true

require 'bitcoin'
require 'httparty'
require 'bigdecimal/util'
require 'dotenv'
Dotenv.load

require_relative '../lib/errors/tx_errors'
require_relative '../lib/errors/wallet_errors'
require_relative '../lib/errors/mempool_errors'

require_relative '../lib/cli'
require_relative '../lib/utils/utils'
require_relative '../lib/api/mempool'
require_relative '../lib/wallet/wallet'
require_relative '../lib/wallet/transaction_handler'
require_relative '../lib/wallet/wallet_manager'

CLI.new.start
