# Crypto Exchange Architecture

A simple demo crypto exchange where users can convert one cryptocurrency into another. Admins can monitor all orders and balances.

---

## 🧱 Database Schema

### 1. `users`
| Field         | Type     | Description                     |
|---------------|----------|---------------------------------|
| id            | UUID     | Primary key                     |
| email         | VARCHAR(100)   | Unique user email         |
| is_admin      | BOOLEAN  | If the user admin               |
| created_at    | DATETIME | Timestamp of account creation   |
| updated_at    | DATETIME | Last update time                |

---

### 2. `currencies`
| Field         | Type     | Description                     |
|---------------|----------|---------------------------------|
| id            | UUID     | Primary key                    |
| code          | VARCHAR(10)   | Currency code (e.g. USDT, BTC)               |
| name          | VARCHAR(20) | Full name of currency   |
| network_id    | INT | ID of network   |
| network_name    | VARCHAR(50) | Name of network   |
| contract_address    | VARCHAR(66) | Smart contract address (null for native token)   |
| decimals      | INT | Number of decimal places (e.g., 8 for BTC, 6 for USDT)  |
| enabled       | BOOL | If the currency is active                |

---

### 3 `orders`
| Field              | Type     | Description                                      |
|--------------------|----------|--------------------------------------------------|
| id                 | UUID     | Primary key                                      |
| user_id            | UUID     | Foreign key to `users` table                     |
| wallet_id_from        | UUID  | Foreign key to `wallets` (source wallet)                    |
| wallet_id_to        | UUID   | Foreign key to `wallets` (destination wallet)      |
| send_amount   | DECIMAL  | Amount to send (in source currency)                         |
| estimated_received | DECIMAL  | Estimated amount user will receive (in destination currency)                  
| exchange_rate      | DECIMAL  | Rate at time of order (e.g., 1 USDT = 0.000002 BTC) |
| exchange_fee_pct   | DECIMAL  | Fee percentage (e.g., 1.5%)                      |
| network_fee    | DECIMAL  | Estimated fee (in destination currency)                |
| status             | TINYINT   | Status: 0 = pending, 1 = completed, 2 = failed, ...                    |
| tx_hash_from         | VARCHAR(66) | Blockchain transaction hash for sent currency (nullable)                      
| tx_hash_to         | VARCHAR(66) | Blockchain transaction hash for received currency (nullable)    |            
| created_at         | DATETIME | Order creation timestamp                         |
| updated_at    | DATETIME | Last update time               |

---

### 4 `wallets`
| Field        | Type     | Description                                |
|--------------|----------|--------------------------------------------|
| id           | UUID     | Primary key                                |
| currency_id     | UUID   | Foreign key to `currencies` table     |
| address      | VARCHAR(42)  | Wallet address             |
| is_internal      | BOOLEAN  | Whether the wallet is internal or external             |

---

## 🌐 API Endpoints

### 🚀 Public (User)

---

#### 1. `GET /api/currencies`
- **Description**: Returns all available currencies and networks.
- **Input:**

- **Output:**
  | Name              | Type     | Description                            |
  |-------------------|----------|----------------------------------------|
  | currencies     | ARRAY of (currency: ENUM, network: ENUM) | List of supported currencies |

---

#### 2. `GET /api/order/quote`
- **Description**: Returns a quote including rate, fees, estimated output. (not saved in db)
- **Input:**
  | Name           | Type     | Description                             |
  |----------------|----------|-----------------------------------------|
  | amount         | DECIMAL  | Amount to exchange                      |
  | currency_from  |  (currency: ENUM, network: ENUM)   | Source currency/network            |
  | currency_to    | (currency: ENUM, network: ENUM)    | Target currency/network             |

- **Output:** - quote object
  | Name              | Type     | Description                            |
  |-------------------|----------|----------------------------------------|
  | exchange_rate     | DECIMAL  | Real-time rate                         |
  | exchange_fee_pct  | DECIMAL  | Fee percentage                         |
  | network_fee_amt   | DECIMAL  | Estimated network fee in target currency       |
  | estimated_received| DECIMAL  | Amount user will get after fees        |

---

#### 3. `POST /api/order/create`
- **Description**: Creates a new exchange order.
- **Input:** - create order object
  | Name           | Type     | Description                             |
  |----------------|----------|-----------------------------------------|
  | email          | STRING   | User's email                              |
  | amount         | DECIMAL  | Amount to exchange                      |
  | currency_from  |  (currency: ENUM, network: ENUM)   | Source currency (e.g., USDT)            |
  | currency_to    | (currency: ENUM, network: ENUM)    | Target currency (e.g., BTC)             |
  | address_to     | STRING   | Recipient wallet address                   |

- **Output:**
  | Name              | Type     | Description                            |
  |-------------------|----------|----------------------------------------|
  | order_id          | UUID     | Created order ID                       |
  | status            | STRING   | Order status (e.g., pending)         |

---

#### 4. `GET /api/order/:id`
- **Description**: Fetch details of a specific order.
- **Input:**
  | Name           | Type     | Description                             |
  |----------------|----------|-----------------------------------------|
  | order_id          | UUID   |  Order ID                              |
- **Output:** - order object
  | Name              | Type     | Description                            |
  |-------------------|----------|----------------------------------------|
  | order_id          | UUID     | Order ID                               |
  | email          | STRING   | User email                              |
  | currency_from  |  (currency: ENUM, network: ENUM)   | Source currency (e.g., USDT)            |
  | currency_to    | (currency: ENUM, network: ENUM)    | Target currency (e.g., BTC)             |
  | exchange_rate     | DECIMAL  | Fixed rate at order time               |
  | exchange_fee_amt  | DECIMAL  | Exchange fee in target currency        |
  | network_fee_amt   | DECIMAL  | Network fee in target currency         |
   | amount_from       | DECIMAL  | Amount user sent |
  | estimated_received| DECIMAL  | Final amount to be received                          |
  | address_from        | STRING   | Sender address                      |
  | address_to        | STRING   | Recipient address                      |
  | status            | STRING   | Order status                                 |
  | tx_hash_from            | STRING   | Blockchain TX hash (sending side)                                 |
  | tx_hash_to           | STRING   | Blockchain TX hash (receiving side)                                 |

---

### 🔐 Admin

---

#### 1. `GET /api/admin/orders`
- **Description**: Lists all orders across users.
- **Input:**
  | Name           | Type     | Description                             |
  |----------------|----------|-----------------------------------------|
  | page          | INT   |  Page number (default: 1)                              |
  | page_size          | INT   |  Number of results per page (default: 20)                            |
- **Output:**
  | Name      | Type     | Description           |
  |-----------|----------|-----------------------|
  | orders    | ARRAY    | List of all orders    |

---

#### 2. `GET /api/admin/wallet/:id`
- **Description**:    Shows a specific wallet's details.
- **Input:**
  | Name           | Type     | Description                             |
  |----------------|----------|-----------------------------------------|
  | wallet_id          | UUID   |  Wallet ID                              |
- **Output:** - wallet object
  | Name      | Type     | Description                        |
  |-----------|----------|------------------------------------|
  | wallet_id   | UUID    | Wallet ID |
  | address   | STRING    | Wallet address |
  | currency   | (currency: ENUM, network: ENUM)    | Target currency (e.g., BTC)             |
  | balance   | STRING    | Wallet balance |
  | is_internal   | BOOLEAN | Whether the wallet is internal or external |

#### 3. `GET /api/admin/wallets`
- **Description**: Lists all wallets and balances.
- **Input:**
  | Name           | Type     | Description                             |
  |----------------|----------|-----------------------------------------|
  | page          | INT   |  Page number (default: 1)                              |
  | page_size          | INT   |  Number of results per page (default: 20)                            |
- **Output:**
  | Name      | Type     | Description                        |
  |-----------|----------|------------------------------------|
  | wallets   | ARRAY    | List of wallet balances by currency/network |