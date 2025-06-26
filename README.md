# Bitcoin CLI Wallet

A command-line interface (CLI) for managing Bitcoin HD wallets on Signet.  
You can list, create, and restore wallets, query balances, and send transactions—all from your terminal.

## Features

- Create new HD wallets (BIP84 P2WPKH) - currently supports a single address
- Restore wallets from mnemonic phrases  
- List existing wallets with balances  
- Send BTC (using `mempool.space` API for UTXOs & broadcasting)  
- Interactive menus powered by TTY::Prompt, spinners, and colored output

## Prerequisites

- Ruby 3.4.4+  
- Bundler  
- Git  
- (Optional) Docker & Docker Compose  
- A `.env` file in project root (you can copy & customize `.env.example`)

## Installation

1. Clone the repo  
   ```bash
   git clone https://github.com/joYyHack/bitcoin-wallet
   cd bitcoin-wallet
   ```

2. Install gems  
   ```bash
   bundle install
   ```
   
3. Create `.env` file from the example
## Usage

### Run locally

```bash
ruby ./bin/main.rb
```

### Via Docker Compose

Build and run an interactive container:

```bash
docker compose run --rm bitcoin-wallet
```

By default the container mounts your local repository and reads `.env`, so any wallets you create persist in `./wallets/<network>`.

## Environment Variables

- `WALLET_NAME`      – ASCII title banner in the CLI  
- `DEFAULT_NETWORK`  – Bitcoin network to use (only `signet` currently available)

See [`.env.example`](.env.example) for defaults.

## Project Structure

- `bin/main.rb`          – entry point script  
- `lib/cli.rb`           – interactive menu logic  
- `lib/utils/utils.rb`   – helper methods (BTC⇄sats, formatting)  
- `lib/api/mempool.rb`   – UTXO lookup, fee‐rate, broadcast via mempool.space  
- `lib/wallet/*.rb`      – Wallet, WalletManager, TransactionHandler, error classes  
- `docker-compose.yml`   – Docker Compose service for interactive CLI  
- `.env.example`         – sample environment configuration  

## Testing

```bash
bundle exec rspec
```

## Mini Demo

https://github.com/user-attachments/assets/e18b4cfe-7f31-4252-bd46-497bd73c58a9


