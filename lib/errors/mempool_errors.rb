# frozen_string_literal: true

module MempoolErrors
  class MempoolError < StandardError; end
  class MempoolBroadcastError < MempoolError; end
end
