class DbSchema {
  DbSchema._();

  static const int version = 5;

  static const List<String> createStatements = [
    '''
    CREATE TABLE customers (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      phone TEXT NOT NULL,
      address TEXT,
      notes TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
    ''',
    '''
    CREATE TABLE companies (
      id TEXT PRIMARY KEY,
      owner_id TEXT,
      name TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'General',
      image_base64 TEXT,
      is_global INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
    ''',
    '''
    CREATE TABLE products (
      id TEXT PRIMARY KEY,
      company_id TEXT,
      company_name TEXT,
      name TEXT NOT NULL,
      unit TEXT NOT NULL DEFAULT 'pack',
      measure TEXT NOT NULL DEFAULT 'box',
      price_paise INTEGER NOT NULL DEFAULT 0,
      stock_qty INTEGER NOT NULL DEFAULT 0,
      low_stock_threshold INTEGER NOT NULL DEFAULT 5,
      track_stock INTEGER NOT NULL DEFAULT 1,
      barcode TEXT,
      image_base64 TEXT,
      date_system TEXT NOT NULL DEFAULT 'AD',
      mfg_date TEXT,
      expiry_date TEXT,
      remark TEXT,
      rack TEXT,
      col TEXT,
      visual_hash TEXT,
      keywords TEXT,
      is_global INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
    ''',
    '''
    CREATE TABLE stock_movements (
      id TEXT PRIMARY KEY,
      product_id TEXT NOT NULL,
      delta INTEGER NOT NULL,
      reason TEXT NOT NULL,
      ref_id TEXT,
      note TEXT,
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE credit_sales (
      id TEXT PRIMARY KEY,
      customer_id TEXT NOT NULL,
      total_paise INTEGER NOT NULL DEFAULT 0,
      sale_date INTEGER NOT NULL,
      note TEXT,
      invoice_no TEXT,
      is_void INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
    ''',
    '''
    CREATE TABLE credit_sale_items (
      id TEXT PRIMARY KEY,
      credit_sale_id TEXT NOT NULL,
      product_id TEXT,
      product_name TEXT NOT NULL,
      qty INTEGER NOT NULL,
      unit_price_paise INTEGER NOT NULL,
      line_total_paise INTEGER NOT NULL,
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE payments (
      id TEXT PRIMARY KEY,
      customer_id TEXT NOT NULL,
      amount_paise INTEGER NOT NULL,
      payment_date INTEGER NOT NULL,
      method TEXT NOT NULL DEFAULT 'cash',
      note TEXT,
      receipt_no TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
    ''',
    '''
    CREATE TABLE reminders (
      id TEXT PRIMARY KEY,
      customer_id TEXT NOT NULL,
      type TEXT NOT NULL,
      scheduled_at INTEGER NOT NULL,
      message TEXT NOT NULL,
      is_sent INTEGER NOT NULL DEFAULT 0,
      is_cancelled INTEGER NOT NULL DEFAULT 0,
      local_notification_id INTEGER,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE sync_queue (
      id TEXT PRIMARY KEY,
      table_name TEXT NOT NULL,
      row_id TEXT NOT NULL,
      payload TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_companies_name ON companies(name)',
    'CREATE INDEX IF NOT EXISTS idx_products_company ON products(company_id)',
    'CREATE INDEX IF NOT EXISTS idx_products_name ON products(name)',
    'CREATE INDEX IF NOT EXISTS idx_sync_queue_created ON sync_queue(created_at)',
  ];

  static const List<String> upgradeV5Statements = [
    '''
    CREATE TABLE IF NOT EXISTS companies (
      id TEXT PRIMARY KEY,
      owner_id TEXT,
      name TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'General',
      image_base64 TEXT,
      is_global INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
    ''',
    'ALTER TABLE products ADD COLUMN company_id TEXT',
    'ALTER TABLE products ADD COLUMN company_name TEXT',
    'ALTER TABLE products ADD COLUMN measure TEXT',
    'ALTER TABLE products ADD COLUMN date_system TEXT',
    'ALTER TABLE products ADD COLUMN mfg_date TEXT',
    'ALTER TABLE products ADD COLUMN expiry_date TEXT',
    'ALTER TABLE products ADD COLUMN remark TEXT',
    'ALTER TABLE products ADD COLUMN rack TEXT',
    'ALTER TABLE products ADD COLUMN col TEXT',
    'ALTER TABLE products ADD COLUMN is_global INTEGER DEFAULT 0',
    '''
    CREATE TABLE IF NOT EXISTS sync_queue (
      id TEXT PRIMARY KEY,
      table_name TEXT NOT NULL,
      row_id TEXT NOT NULL,
      payload TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )
    ''',
  ];
}