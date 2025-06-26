# frozen_string_literal: true

module WalletErrors
  class WalletError < StandardError; end
  class WalletNameAlreadyExists < WalletError; end
  class WalletNameRequired < WalletError; end
  class WalletNotFound < WalletError; end
  class WalletDuplicateKey < WalletError; end
end
