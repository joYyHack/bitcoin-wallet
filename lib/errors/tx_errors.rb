# frozen_string_literal: true

module TxErrors
  class TxError < StandardError; end
  class TxInsufficientBalance < TxError; end
end
